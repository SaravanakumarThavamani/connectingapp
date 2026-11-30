# Setup (free Spark plan only - no Storage, no Cloud Functions)

## What changed
- Firebase Storage removed (it now needs the paid Blaze plan).
- Profile photos and chat photos are resized + compressed and saved inside
  Firestore documents as base64 (profile 256px, chat 720px).
- Everything else is free-tier: Auth (Email, Google, Phone), Firestore, WebRTC (STUN).

## 1. Packages
    flutter pub remove firebase_storage
    flutter pub get
Keep google_sign_in on the latest 7.x (the code uses the v7 API). Do NOT pin ^6.

## 2. Firebase config
    flutterfire configure --project=callingapp-42938 --platforms=android

## 3. Console
- Authentication -> Sign-in method: enable Email/Password, Google, Phone.
  Phone: add test numbers (free, no SMS). Real SMS is limited on the free plan.
- Firestore Database -> create -> Rules tab -> paste firestore.rules -> Publish.
- Do not enable Storage.

## 4. Android
- applicationId must be com.saravanan.callapp
- Add SHA-1 and SHA-256 (cd android; ./gradlew signingReport) in
  Project settings -> Android app, then download google-services.json again
  into android/app/ (Google sign-in needs the web client it then contains).
- minSdk 23+, permissions: INTERNET, CAMERA, RECORD_AUDIO,
  MODIFY_AUDIO_SETTINGS, ACCESS_NETWORK_STATE, BLUETOOTH_CONNECT.

## Free-tier limits to know
- Firestore: 50k reads / 20k writes / 1 GiB per day-month limits; chat loads the last 100 messages.
- Photos must stay under ~700 KB after compression (handled automatically).
- Calls use STUN only; some mobile networks need a TURN server (not free).
- Incoming calls ring only while the app is open (closed-app ringing needs paid Functions).
