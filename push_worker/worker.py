"""
ChatCall push sender (free).  Sends a push notification when:
  * someone calls you            (calls  status == ringing)
  * you receive a chat message   (chats  unread counter goes up)
  * someone sends you a friend request / accepts yours (friendships)

Why this exists: Firebase Cloud Functions need the paid Blaze plan. This small
script does the same job on the free Spark plan - it just has to keep running
on any always-on computer (see README.md).
"""
import logging
import os
import threading
import time
from http.server import BaseHTTPRequestHandler, HTTPServer
from datetime import datetime, timedelta, timezone

import firebase_admin
from firebase_admin import credentials, firestore, messaging
from google.cloud.firestore_v1.base_query import FieldFilter

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(message)s")
log = logging.getLogger("push")

def _find_key():
    """Env var first, then next to worker.py, then Render's secret-file folder."""
    here = os.path.dirname(os.path.abspath(__file__))
    for p in (
        os.environ.get("GOOGLE_APPLICATION_CREDENTIALS"),
        os.path.join(here, "serviceAccountKey.json"),
        "/etc/secrets/serviceAccountKey.json",
        "serviceAccountKey.json",
    ):
        if p and os.path.exists(p):
            return p
    raise SystemExit(
        "serviceAccountKey.json not found. On Render add it under "
        "Environment -> Secret Files (filename serviceAccountKey.json)."
    )


KEY = _find_key()
CHANNEL = "cc_alerts"  # messages / friend requests (MainActivity.kt)
CALL_CHANNEL = "cc_calls"  # ringing channel for calls (MainActivity.kt)

firebase_admin.initialize_app(credentials.Certificate(KEY))
db = firestore.client()


class Health(BaseHTTPRequestHandler):
    """Tiny web page so Render (free web service) + a pinger keep us awake."""

    def do_GET(self):
        self.send_response(200)
        self.end_headers()
        self.wfile.write(b"ok")

    do_HEAD = do_GET

    def log_message(self, *a):
        pass


# ----------------------------------------------------------------- helpers
def user_doc(uid):
    snap = db.collection("users").document(uid).get()
    return snap.to_dict() or {}


def name_of(uid):
    return (user_doc(uid).get("name") or "Someone").strip()


def push(uid, title, body, data, ttl_seconds=3600, channel=CHANNEL, is_call=False):
    """Send to every device token saved for [uid]; drop dead tokens."""
    tokens = list(user_doc(uid).get("fcmTokens") or [])
    if not tokens:
        log.warning("push -> %s: NO fcmTokens saved (open the app and sign in on that phone)", uid)
        return
    message = messaging.MulticastMessage(
        tokens=tokens,
        notification=messaging.Notification(title=title, body=body),
        data={k: str(v) for k, v in data.items()},
        android=messaging.AndroidConfig(
            priority="high",
            ttl=timedelta(seconds=ttl_seconds),
            notification=messaging.AndroidNotification(
                channel_id=channel,
                sound="default",
                priority="max" if is_call else "high",
                visibility="public",
                default_vibrate_timings=True,
            ),
        ),
    )
    result = messaging.send_each_for_multicast(message)
    dead = [
        t
        for t, r in zip(tokens, result.responses)
        if not r.success and isinstance(r.exception, messaging.UnregisteredError)
    ]
    if dead:
        db.collection("users").document(uid).update(
            {"fcmTokens": firestore.ArrayRemove(dead)}
        )
    log.info("push -> %s (%s): %s ok / %s failed",
             uid, data.get("type"), result.success_count, result.failure_count)
    for r in result.responses:
        if not r.success:
            log.warning("  token failed: %r", r.exception)


class Listener:
    """Runs handler(change) for changes that arrive AFTER the first snapshot."""

    def __init__(self, query, handler, seed=None):
        self.ready = False
        self.handler = handler
        self.seed = seed
        self.watch = query.on_snapshot(self._on_snapshot)

    def _on_snapshot(self, docs, changes, read_time):
        try:
            for ch in changes:
                if not self.ready:
                    if self.seed:
                        self.seed(ch.document)
                    continue
                self.handler(ch)
        except Exception:  # never let a bad doc kill the listener
            log.exception("handler failed")
        self.ready = True


# ---------------------------------------------------------------- messages
last_unread = {}  # (chatId, uid) -> unread count we have already seen


def _send_msg_push(doc, d, uid, sender):
    push(
        uid,
        name_of(sender) if sender else "New message",
        d.get("lastMessage") or "New message",
        {"type": "message", "chatId": doc.id, "fromId": sender or ""},
    )


def seed_chat(doc):
    d = doc.to_dict() or {}
    sender = d.get("lastSenderId")
    pushed = d.get("pushed") or {}
    for uid, n in (d.get("unread") or {}).items():
        last_unread[(doc.id, uid)] = n
        # arrived while the worker was down -> send it now
        if uid != sender and uid in pushed and n > pushed[uid]:
            _send_msg_push(doc, d, uid, sender)
            doc.reference.update({f"pushed.{uid}": n})


def on_chat(ch):
    if ch.type.name == "REMOVED":
        return
    doc = ch.document
    d = doc.to_dict()
    sender = d.get("lastSenderId")
    pushed = d.get("pushed") or {}
    for uid, n in (d.get("unread") or {}).items():
        before = last_unread.get((doc.id, uid), 0)
        last_unread[(doc.id, uid)] = n
        if uid != sender and n > before:
            _send_msg_push(doc, d, uid, sender)
        if pushed.get(uid) != n:
            doc.reference.update({f"pushed.{uid}": n})


# ------------------------------------------------------------------- calls
# Call pushes are DATA-ONLY (no "notification" block). That makes Android wake
# the app's background handler, which shows the full-screen ringing UI
# (flutter_callkit_incoming) even when the app is closed.
def push_data(uids, data, ttl_seconds=45):
    for uid in uids:
        tokens = list(user_doc(uid).get("fcmTokens") or [])
        if not tokens:
            log.warning("call push -> %s: NO fcmTokens saved", uid)
            continue
        message = messaging.MulticastMessage(
            tokens=tokens,
            data={k: str(v) for k, v in data.items()},
            android=messaging.AndroidConfig(
                priority="high", ttl=timedelta(seconds=ttl_seconds)
            ),
        )
        result = messaging.send_each_for_multicast(message)

        dead = []
        for t, r in zip(tokens, result.responses):
            if not r.success:
                log.warning("  call token failed: %r", r.exception)
                if isinstance(r.exception, messaging.UnregisteredError):
                    dead.append(t)
        if dead:
            db.collection("users").document(uid).update(
                {"fcmTokens": firestore.ArrayRemove(dead)}
            )

        log.info("call push -> %s (%s): %s ok / %s failed",
                 uid, data.get("type"), result.success_count, result.failure_count)


def call_targets(d):
    """Who should ring: the callee, or every group member except the caller."""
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


rung = {}  # callId -> uids we already rang (so people added mid-call ring once)


def on_call(ch):
    doc = ch.document
    d = doc.to_dict() or {}
    if ch.type.name == "REMOVED":
        # No longer ringing (answered, declined, cancelled, missed, ended):
        # stop every phone that is still showing the ringing screen.
        uids = rung.pop(doc.id, set())
        # A REMOVED event carries the OLD data (always "ringing"), so read the
        # real, current status from Firestore.
        try:
            cur = db.collection("calls").document(doc.id).get().to_dict() or {}
        except Exception:
            cur = d
        status = cur.get("status")
        log.info("call %s left ringing -> status=%s (worker v3)", doc.id, status)
        if status == "accepted" and not cur.get("isGroup"):
            # Answered: do not cancel, or the answering phone's native call
            # UI is torn down in the middle of connecting.
            log.info("call %s answered - not sending cancel", doc.id)
            return
        if uids:
            push_data(uids, call_payload(doc.id, d, "call_cancel"), ttl_seconds=30)
        return

    created = d.get("createdAt")
    if created and datetime.now(timezone.utc) - created > timedelta(seconds=60):
        return  # stale
    already = rung.setdefault(doc.id, set())
    targets = call_targets(d)
    # People added in the middle of a group call ring from the moment they are
    # added (see "invites" in group_call_provider.dart).
    new = [u for u in targets if u not in already and u not in (d.get("declined") or [])
           and u not in (d.get("joined") or [])]
    if not new:
        return
    already.update(new)
    push_data(new, call_payload(doc.id, d), ttl_seconds=45)


# ----------------------------------------------------------------- friends
def on_friendship(ch):
    d = ch.document.to_dict()
    requester = d.get("requesterId")
    others = [m for m in d.get("members", []) if m != requester]
    if not others or not requester:
        return
    if ch.type.name == "ADDED" and d.get("status") == "pending":
        push(others[0], "New friend request",
             f"{name_of(requester)} wants to connect with you",
             {"type": "friend_request", "fromId": requester})
    elif ch.type.name == "MODIFIED" and d.get("status") == "accepted":
        push(requester, "Request accepted",
             f"{name_of(others[0])} accepted your friend request",
             {"type": "friend_accept", "fromId": others[0]})


if __name__ == "__main__":
    import sys

    if len(sys.argv) == 3 and sys.argv[1] == "--test":
        # python worker.py --test <uid>   sends a test call + message push
        push(sys.argv[2], "Test call", "Incoming voice call",
             {"type": "call"}, ttl_seconds=45, channel=CALL_CHANNEL, is_call=True)
        push(sys.argv[2], "Test message", "Hello from the push worker",
             {"type": "message"})
        sys.exit(0)

    Listener(db.collection("chats"), on_chat, seed=seed_chat)
    Listener(db.collection("calls").where(filter=FieldFilter("status", "==", "ringing")), on_call)
    Listener(db.collection("friendships"), on_friendship)
    log.info("Push worker running. Press Ctrl+C to stop.")
    try:
        HTTPServer(("0.0.0.0", int(os.environ.get("PORT", "10000"))), Health).serve_forever()
    except KeyboardInterrupt:
        pass