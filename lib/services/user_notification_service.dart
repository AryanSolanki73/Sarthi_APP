import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Native Android local notification helper for student transit alerts.
class UserNotificationService {
  static const MethodChannel _channel =
      MethodChannel('com.sarthi.app/notifications');
  static bool _initialized = false;

  static Future<void> initialize() async {
    if (_initialized || kIsWeb) return;
    try {
      await _channel.invokeMethod<bool>('initialize');
      _initialized = true;
    } catch (e) {
      debugPrint('UserNotificationService init notice: $e');
    }
  }

  static Future<void> showDestinationReachedNotification({
    required int id,
    required String title,
    required String body,
  }) async {
    if (kIsWeb) return;
    try {
      await initialize();
      await _channel.invokeMethod<bool>('showNotification', {
        'id': id,
        'title': title,
        'body': body,
      });
    } catch (e) {
      debugPrint('UserNotificationService show notice: $e');
    }
  }
}

