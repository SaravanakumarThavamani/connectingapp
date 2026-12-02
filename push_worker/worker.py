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
from datetime import datetime, timedelta, timezone

import firebase_admin
from firebase_admin import credentials, firestore, messaging
from google.cloud.firestore_v1.base_query import FieldFilter

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(message)s")
log = logging.getLogger("push")

KEY = os.environ.get("GOOGLE_APPLICATION_CREDENTIALS", "serviceAccountKey.json")
CHANNEL = "cc_alerts"  # created in MainActivity.kt

firebase_admin.initialize_app(credentials.Certificate(KEY))
db = firestore.client()


# ----------------------------------------------------------------- helpers
def user_doc(uid):
    snap = db.collection("users").document(uid).get()
    return snap.to_dict() or {}


def name_of(uid):
    return (user_doc(uid).get("name") or "Someone").strip()


def push(uid, title, body, data, ttl_seconds=3600):
    """Send to every device token saved for [uid]; drop dead tokens."""
    tokens = list(user_doc(uid).get("fcmTokens") or [])
    if not tokens:
        return
    message = messaging.MulticastMessage(
        tokens=tokens,
        notification=messaging.Notification(title=title, body=body),
        data={k: str(v) for k, v in data.items()},
        android=messaging.AndroidConfig(
            priority="high",
            ttl=timedelta(seconds=ttl_seconds),
            notification=messaging.AndroidNotification(
                channel_id=CHANNEL, sound="default"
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


def seed_chat(doc):
    for uid, n in (doc.to_dict().get("unread") or {}).items():
        last_unread[(doc.id, uid)] = n


def on_chat(ch):
    if ch.type.name == "REMOVED":
        return
    doc = ch.document
    d = doc.to_dict()
    sender = d.get("lastSenderId")
    for uid, n in (d.get("unread") or {}).items():
        before = last_unread.get((doc.id, uid), 0)
        last_unread[(doc.id, uid)] = n
        if uid != sender and n > before:
            push(
                uid,
                name_of(sender) if sender else "New message",
                d.get("lastMessage") or "New message",
                {"type": "message", "chatId": doc.id, "from": sender or ""},
            )


# ------------------------------------------------------------------- calls
def on_call(ch):
    if ch.type.name != "ADDED":
        return
    d = ch.document.to_dict()
    created = d.get("createdAt")
    if created and datetime.now(timezone.utc) - created > timedelta(seconds=60):
        return  # stale
    callee = d.get("calleeId")
    if not callee:
        return
    kind = "video" if d.get("video") else "voice"
    push(
        callee,
        d.get("callerName") or "Incoming call",
        f"Incoming {kind} call",
        {"type": "call", "callId": ch.document.id, "from": d.get("callerId", "")},
        ttl_seconds=45,  # a call that rang out is useless later
    )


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
             {"type": "friend_request", "from": requester})
    elif ch.type.name == "MODIFIED" and d.get("status") == "accepted":
        push(requester, "Request accepted",
             f"{name_of(others[0])} accepted your friend request",
             {"type": "friend_accept", "from": others[0]})


if __name__ == "__main__":
    Listener(db.collection("chats"), on_chat, seed=seed_chat)
    Listener(db.collection("calls").where(filter=FieldFilter("status", "==", "ringing")), on_call)
    Listener(db.collection("friendships"), on_friendship)
    log.info("Push worker running. Press Ctrl+C to stop.")
    try:
        threading.Event().wait()
    except KeyboardInterrupt:
        pass
