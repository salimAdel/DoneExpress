import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyA_WebPlaceholderKey_DoneExpress',
    appId: '1:100000000000:web:doneexpress000web',
    messagingSenderId: '100000000000',
    projectId: 'doneexpress-shipping',
    authDomain: 'doneexpress-shipping.firebaseapp.com',
    storageBucket: 'doneexpress-shipping.appspot.com',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCrlubjymB3wNkkok1oCqSIgCh16JKEAtA',
    appId: '1:533321347003:android:749a3c3e672c2d5fd29e9e',
    messagingSenderId: '533321347003',
    projectId: 'done-express',
    storageBucket: 'done-express.firebasestorage.app',
  );
  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyDPyiVeT8pQ96atpMzPSJlwBOLFxT2Q-f0',
    appId: '1:533321347003:ios:dac0155ac6dac7b7d29e9e',
    messagingSenderId: '533321347003',
    projectId: 'done-express',
    storageBucket: 'done-express.firebasestorage.app',
    iosBundleId: 'com.doneexpress.app',
  );
}
