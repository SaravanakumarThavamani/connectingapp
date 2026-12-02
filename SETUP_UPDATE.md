# ChatCall update: friends, free push notifications, Google sign-in

## 1. Copy the files
Copy everything in this folder over your project (same paths). Changed/new:
lib/core/friend_repository.dart (new), lib/core/push_service.dart (new),
lib/core/auth_repository.dart, lib/features/contacts/contacts_screen.dart,
lib/features/home/home_screen.dart, lib/features/chat/call_launcher.dart,
lib/features/chat/chat_screen.dart, lib/features/auth/login/login_screen.dart,
lib/features/auth/signup/signup_screen.dart, firestore.rules,
android/app/src/main/AndroidManifest.xml, android/app/src/main/kotlin/com/example/connectingapp/MainActivity.kt

## 2. Add the push package
    flutter pub add firebase_messaging
    flutter pub get

## 3. Publish the new rules
Firebase console -> Firestore Database -> Rules -> paste firestore.rules -> Publish.
Chats and calls now work only between accepted friends. Old chats between people
who are not friends yet are read-only until they add each other.

## 4. Fix Google sign-in (the real cause)
Your google-services.json has an empty "oauth_client" list, so Google sign-in
cannot work. Fix:
1. In android folder run:  .\gradlew signingReport   (copy SHA-1 and SHA-256 of "debug")
2. Firebase console -> Project settings -> Your apps (com.saravanan.callapp) -> add both fingerprints.
3. Authentication -> Sign-in method -> Google -> Enable -> Save.
4. Download google-services.json again -> replace android/app/google-services.json.
   Open it: "oauth_client" must now contain entries (one with client_type 3).
5. flutter clean, flutter run.
If it still says not configured, paste the client_type 3 "client_id" into
AuthRepository.kGoogleServerClientId.

## 5. Run the free push sender
Cloud Functions need the paid plan, so a small script sends the notifications.
1. Firebase console -> Project settings -> Service accounts -> Generate new private key.
   Save it as push_worker/serviceAccountKey.json (never put it in the app or share it).
2. cd push_worker ; pip install -r requirements.txt ; python worker.py
3. Leave it running. Notifications only go out while it runs, so use an always-on
   computer (your PC for testing; a free always-on VM for real use).
The app saves each phone's token automatically after sign-in.

## Notes
- Calls ring as a notification when the app is closed; tapping it opens the app
  and the incoming-call screen appears if the call is still ringing (45 s).
- Android 13+ asks for notification permission the first time.
