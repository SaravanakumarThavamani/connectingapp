"""
ChatCall push worker (free). Sends a push when:
  * someone calls you         (calls  status == ringing)
  * you get a chat message    (chats  unread counter goes up)
  * a friend request arrives / is accepted (friendships)

Runs on Render's free web service: the small web page at the bottom lets a
pinger (UptimeRobot, every 5 min) keep it awake.
"""
import base64
import json
import logging
import os
from datetime import datetime, timedelta, timezone
from http.server import BaseHTTPRequestHandler, HTTPServer

import firebase_admin
from firebase_admin import credentials, firestore, messaging
from google.cloud.firestore_v1.base_query import FieldFilter

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(message)s")
log = logging.getLogger("push")

CHANNEL = "cc_alerts"  # messages / friend requests (MainActivity.kt)
CALL_TTL = 60  # seconds a call push stays valid
CALL_STALE = 90  # ignore ringing calls older than this


def _credentials():
    """Key from: env FIREBASE_KEY_JSON (whole JSON text), a file path in
    GOOGLE_APPLICATION_CREDENTIALS, next to worker.py, or Render's /etc/secrets."""
    raw = os.environ.get("FIREBASE_KEY_JSON")
    b64 = os.environ.get("FIREBASE_KEY_B64")
    if b64 and not raw:  # whole key file, base64-encoded (one single line)
        b64 = b64.strip()
        if len(b64) < 500:  # a real key file is ~3000+ chars, so this is NOT it
            raise SystemExit(
                f"FIREBASE_KEY_B64 is only {len(b64)} characters (starts with {b64[:6]!r}). "
                "A real key is about 3000+ characters. You pasted the wrong text "
                "(probably the key ID). Re-run the PowerShell copy command and paste again."
            )
        try:
            raw = base64.b64decode(b64).decode("utf-8")
        except Exception:
            raise SystemExit(
                f"FIREBASE_KEY_B64 ({len(b64)} chars) is not valid base64 of the key file. "
                "Re-run the PowerShell copy command and paste again."
            )
    if raw:
        # tolerate extra text around the JSON (``` fences, quotes, spaces)
        start, end = raw.find("{"), raw.rfind("}")
        if start == -1 or end == -1:
            # no braces => it is NOT the key, so showing the first chars is safe
            raise SystemExit(
                f"FIREBASE_KEY_JSON is {len(raw)} characters long and starts with "
                f"{raw[:6]!r} - that is not the key file text (it must start with {{)."
            )
        return credentials.Certificate(json.loads(raw[start:end + 1]))
    here = os.path.dirname(os.path.abspath(__file__))
    for p in (
        os.environ.get("GOOGLE_APPLICATION_CREDENTIALS"),
        os.path.join(here, "serviceAccountKey.json"),
        "/etc/secrets/serviceAccountKey.json",
    ):
        if p and os.path.exists(p):
            return credentials.Certificate(p)
    raise SystemExit(
        "Firebase key not found. On Render: Environment -> add variable "
        "FIREBASE_KEY_JSON with the whole key JSON, or a Secret File named "
        "serviceAccountKey.json."
    )


firebase_admin.initialize_app(_credentials())
db = firestore.client()


# ----------------------------------------------------------------- helpers
def user_doc(uid):
    return db.collection("users").document(uid).get().to_dict() or {}


def name_of(uid):
    return (user_doc(uid).get("name") or "Someone").strip()


def send(uid, data, notification=None, ttl=3600, channel=CHANNEL):
    """Send to every saved device token of [uid]; remove dead tokens.

    notification=None -> DATA-ONLY push (used for calls, so the app's
    background handler shows the full-screen ringing UI even when closed).
    """
    tokens = list(user_doc(uid).get("fcmTokens") or [])
    if not tokens:
        log.warning("push -> %s: no fcmTokens (open the app and sign in)", uid)
        return
    android = (
        messaging.AndroidConfig(priority="high", ttl=timedelta(seconds=ttl))
        if notification is None
        else messaging.AndroidConfig(
            priority="high",
            ttl=timedelta(seconds=ttl),
            notification=messaging.AndroidNotification(
                channel_id=channel, sound="default", priority="high",
                visibility="public", default_vibrate_timings=True,
            ),
        )
    )
    result = messaging.send_each_for_multicast(
        messaging.MulticastMessage(
            tokens=tokens,
            notification=notification,
            data={k: str(v) for k, v in data.items()},
            android=android,
        )
    )
    dead = []
    for t, r in zip(tokens, result.responses):
        if not r.success:
            log.warning("  token failed: %r", r.exception)
            if isinstance(r.exception, messaging.UnregisteredError):
                dead.append(t)
    if dead:
        db.collection("users").document(uid).update({"fcmTokens": firestore.ArrayRemove(dead)})
    log.info("push -> %s (%s): %s ok / %s failed",
             uid, data.get("type"), result.success_count, result.failure_count)


class Listener:
    """Runs handler(change) for changes after the first snapshot."""

    def __init__(self, query, handler, seed=None):
        self.ready, self.handler, self.seed = False, handler, seed
        self.watch = query.on_snapshot(self._on_snapshot)

    def _on_snapshot(self, docs, changes, read_time):
        try:
            for ch in changes:
                if not self.ready:
                    if self.seed:
                        self.seed(ch.document)
                    continue
                self.handler(ch)
        except Exception:
            log.exception("handler failed")
        self.ready = True


# ---------------------------------------------------------------- messages
last_unread = {}  # (chatId, uid) -> unread count already seen


def push_message(doc, d, uid, sender):
    send(uid,
         {"type": "message", "chatId": doc.id, "fromId": sender or ""},
         messaging.Notification(
             title=name_of(sender) if sender else "New message",
             body=d.get("lastMessage") or "New message"))


def seed_chat(doc):
    d = doc.to_dict() or {}
    sender, pushed = d.get("lastSenderId"), d.get("pushed") or {}
    for uid, n in (d.get("unread") or {}).items():
        last_unread[(doc.id, uid)] = n
        if uid != sender and uid in pushed and n > pushed[uid]:  # missed while down
            push_message(doc, d, uid, sender)
            doc.reference.update({f"pushed.{uid}": n})


def on_chat(ch):
    if ch.type.name == "REMOVED":
        return
    doc, d = ch.document, ch.document.to_dict() or {}
    sender, pushed = d.get("lastSenderId"), d.get("pushed") or {}
    for uid, n in (d.get("unread") or {}).items():
        before = last_unread.get((doc.id, uid), 0)
        last_unread[(doc.id, uid)] = n
        if uid != sender and n > before:
            push_message(doc, d, uid, sender)
        if pushed.get(uid) != n:
            doc.reference.update({f"pushed.{uid}": n})


# ------------------------------------------------------------------- calls
def call_targets(d):
    caller = d.get("callerId")
    if d.get("isGroup"):
        return [m for m in d.get("members", []) if m != caller]
    return [d["calleeId"]] if d.get("calleeId") else []


def call_payload(call_id, d, kind="call"):
    return {
        "type": kind,
        "callId": call_id,
        "callerId": d.get("callerId", ""),
        "callerName": d.get("callerName") or "Incoming call",
        "video": "true" if d.get("video") else "false",
        "isGroup": "true" if d.get("isGroup") else "false",
        "groupName": d.get("groupName", ""),
    }


rung = {}  # callId -> uids already rung


def on_call(ch):
    doc = ch.document
    d = doc.to_dict() or {}

    if ch.type.name == "REMOVED":  # no longer ringing
        uids = rung.pop(doc.id, set())
        try:  # REMOVED carries old data, read the real status
            cur = db.collection("calls").document(doc.id).get().to_dict() or {}
        except Exception:
            cur = d
        status = cur.get("status")
        log.info("call %s left ringing -> %s", doc.id, status)
        if status == "accepted" and not cur.get("isGroup"):
            return  # answered: don't cancel (would tear down the connecting call UI)
        for uid in uids:
            send(uid, call_payload(doc.id, d, "call_cancel"), ttl=30)
        return

    created = d.get("createdAt")
    if created and datetime.now(timezone.utc) - created > timedelta(seconds=CALL_STALE):
        return
    already = rung.setdefault(doc.id, set())
    new = [u for u in call_targets(d)
           if u not in already
           and u not in (d.get("declined") or [])
           and u not in (d.get("joined") or [])]
    already.update(new)
    for uid in new:
        send(uid, call_payload(doc.id, d), ttl=CALL_TTL)


# ----------------------------------------------------------------- friends
def on_friendship(ch):
    d = ch.document.to_dict() or {}
    requester = d.get("requesterId")
    others = [m for m in d.get("members", []) if m != requester]
    if not others or not requester:
        return
    if ch.type.name == "ADDED" and d.get("status") == "pending":
        send(others[0], {"type": "friend_request", "fromId": requester},
             messaging.Notification(title="New friend request",
                                    body=f"{name_of(requester)} wants to connect with you"))
    elif ch.type.name == "MODIFIED" and d.get("status") == "accepted":
        send(requester, {"type": "friend_accept", "fromId": others[0]},
             messaging.Notification(title="Request accepted",
                                    body=f"{name_of(others[0])} accepted your friend request"))


# -------------------------------------------------------------- keep-awake
class Health(BaseHTTPRequestHandler):
    def do_GET(self):
        self.send_response(200)
        self.end_headers()
        self.wfile.write(b"ok")

    do_HEAD = do_GET

    def log_message(self, *a):
        pass


if __name__ == "__main__":
    Listener(db.collection("chats"), on_chat, seed=seed_chat)
    Listener(db.collection("calls").where(filter=FieldFilter("status", "==", "ringing")), on_call)
    Listener(db.collection("friendships"), on_friendship)
    log.info("Push worker running.")
    try:
        HTTPServer(("0.0.0.0", int(os.environ.get("PORT", "10000"))), Health).serve_forever()
    except KeyboardInterrupt:
        pass