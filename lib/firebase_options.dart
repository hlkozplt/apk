// lib/firebase_options.dart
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
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for ios - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.macOS:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for macos - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.windows:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for windows - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for linux - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  // Web Ayarları (Android API Key ile aynı yaptık, genelde çalışır)
  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyDTPbfMBoSEOllYflNE6HmQRL5zfCRnpDE',
    appId: '1:165531624154:web:00000000000000', // Web App ID olmadığı için rastgele, Android için önemli değil
    messagingSenderId: '165531624154',
    projectId: 'besin-takip',
    authDomain: 'besin-takip.firebaseapp.com',
    storageBucket: 'besin-takip.firebasestorage.app',
  );

  // --- ANDROID AYARLARI (SENİN JSON'DAN ALDIKLARIMIZ) ---
  static const FirebaseOptions android = FirebaseOptions(
    // 1. Senin JSON dosyasındaki API Key:
    apiKey: 'AIzaSyDTPbfMBoSEOllYflNE6HmQRL5zfCRnpDE',
    
    // 2. Senin JSON dosyasındaki App ID:
    appId: '1:165531624154:android:1e322066d7bded5df73be3',
    
    // 3. Proje Numarası:
    messagingSenderId: '165531624154',
    
    // 4. Proje ID'si:
    projectId: 'besin-takip',
    
    // 5. Depolama Alanı:
    storageBucket: 'besin-takip.firebasestorage.app',
  );
}