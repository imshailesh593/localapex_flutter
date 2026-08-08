import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError('Firebase is not configured for this platform.');
    }
  }

  // Values from google-services.json
  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyC1W07dqQlwKWSDGPTeKW9X5s8sP9G4sy8',
    appId: '1:1074506745592:android:17d7cd6d404e7b83111d0d',
    messagingSenderId: '1074506745592',
    projectId: 'localapex-f6926',
    storageBucket: 'localapex-f6926.firebasestorage.app',
  );

  // Values from GoogleService-Info.plist
  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyAWtaZYiPJ30G95rN_KqRSkK1WOP9JluUQ',
    appId: '1:1074506745592:ios:c5600e9aa0866340111d0d',
    messagingSenderId: '1074506745592',
    projectId: 'localapex-f6926',
    storageBucket: 'localapex-f6926.firebasestorage.app',
    iosBundleId: 'in.mavericinfotech.localapex',
  );
}
