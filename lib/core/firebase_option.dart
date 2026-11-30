import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError('Web is not configured.');
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError('Only Android is configured.');
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyARBfWswapF7pFhmYEVdCwso6hyhPVtcVg',
    appId: '1:1068655959524:android:af4af0ce58615c8a037bf1',
    messagingSenderId: '1068655959524',
    projectId: 'callingapp-42938',
    storageBucket: 'callingapp-42938.firebasestorage.app',
  );
}
