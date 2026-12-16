import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// File opsi default Firebase untuk platform Web dan Android.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyAIM7_hYMydZV2aDHdcQElErwwX0-DbMa4',
    appId: '1:419520945853:web:apotekita',
    messagingSenderId: '419520945853',
    projectId: 'apotekita',
    authDomain: 'apotekita.firebaseapp.com',
    storageBucket: 'apotekita.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyAIM7_hYMydZV2aDHdcQElErwwX0-DbMa4',
    appId: '1:419520945853:android:5e6021ee7cf84c87d461d4',
    messagingSenderId: '419520945853',
    projectId: 'apotekita',
    storageBucket: 'apotekita.firebasestorage.app',
  );
}
