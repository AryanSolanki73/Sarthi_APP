import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';

import 'app.dart';

/// Initializes dependencies and starts the Flutter application.
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (DefaultFirebaseOptions.isConfigured || kIsWeb) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } else {
    // On Android/iOS, native google-services.json / GoogleService-Info.plist
    // supplies Firebase configuration when --dart-define is not passed.
    await Firebase.initializeApp();
  }
  runApp(const SarthiApp());
}
