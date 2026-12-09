import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

/// Default [FirebaseOptions] for use with this Firebase project.
class DefaultFirebaseOptions {
  static FirebaseOptions? get currentPlatformOrNull {
    if (kIsWeb) {
      return null;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
      case TargetPlatform.windows:
      case TargetPlatform.linux:
      case TargetPlatform.fuchsia:
        return null;
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCtzujnTjX6a9_vgHBsJD21vlr8cwQXHIU',
    appId: '1:437524344390:android:2fb79be55d1dc134866447',
    messagingSenderId: '437524344390',
    projectId: 'nhom10-face-auth',
    storageBucket: 'nhom10-face-auth.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyA4-q989aeMuVMe-6g_OpG2VARA-HfMYQ0',
    appId: '1:437524344390:ios:1883f8563795cafc866447',
    messagingSenderId: '437524344390',
    projectId: 'nhom10-face-auth',
    storageBucket: 'nhom10-face-auth.firebasestorage.app',
    iosBundleId: 'com.example.nhom10',
  );
}
