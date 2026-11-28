import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Helper service to remember the last signed-in email locally.
///
/// Passwords are never persisted to disk; Firebase Auth manages session tokens
/// securely across app restarts.
class CredentialStorage {
  static const String _fileName = 'credentials.json';

  /// Returns the preferences file object from local app storage.
  static Future<File?> _getFile() async {
    try {
      if (Platform.environment.containsKey('FLUTTER_TEST')) {
        return null;
      }
      final directory = await getApplicationDocumentsDirectory();
      return File('${directory.path}/$_fileName');
    } catch (_) {
      return null;
    }
  }

  /// Saves only the user's non-sensitive email address locally.
  static Future<void> saveCredentials({
    required String email,
  }) async {
    try {
      final file = await _getFile();
      if (file == null) return;
      final data = jsonEncode({'email': email.trim()});
      await file.writeAsString(data, flush: true);
    } catch (_) {
      // In case of permission or IO failure, continue without crashing.
    }
  }

  /// Reads the last saved email address and purges any legacy plaintext
  /// password field from disk.
  static Future<Map<String, String>?> loadCredentials() async {
    try {
      final file = await _getFile();
      if (file == null || !await file.exists()) {
        return null;
      }

      final content = await file.readAsString();
      if (content.trim().isEmpty) {
        return null;
      }

      final dynamic decoded = jsonDecode(content);
      if (decoded is Map<String, dynamic>) {
        final email = (decoded['email'] as String? ?? '').trim();
        if (decoded.containsKey('password')) {
          if (email.isNotEmpty) {
            await saveCredentials(email: email);
          } else {
            await clearCredentials();
          }
        }
        if (email.isEmpty) return null;
        return {'email': email};
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Deletes the stored email file from local storage.
  static Future<void> clearCredentials() async {
    try {
      final file = await _getFile();
      if (file != null && await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }
}
