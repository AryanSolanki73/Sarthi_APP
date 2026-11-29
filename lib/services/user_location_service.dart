import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Native Android GPS helper for student live location sharing during EV cart rides.
class UserLocationService {
  static const MethodChannel _channel =
      MethodChannel('com.sarthi.app/location');

  static void Function(double lat, double lng)? _onUpdate;
  static bool _handlerRegistered = false;

  static void _ensureHandler() {
    if (_handlerRegistered || kIsWeb) return;
    _handlerRegistered = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onLocationUpdate') {
        final args = call.arguments as Map<dynamic, dynamic>?;
        final lat = (args?['lat'] as num?)?.toDouble();
        final lng = (args?['lng'] as num?)?.toDouble();
        if (lat != null && lng != null) {
          _onUpdate?.call(lat, lng);
        }
      }
    });
  }

  /// Requests location permission if needed, starts GPS updates, and returns
  /// an initial `(lat, lng)` fix if available.
  static Future<({double lat, double lng})?> startSharing({
    required void Function(double lat, double lng) onLocationUpdate,
  }) async {
    _onUpdate = onLocationUpdate;
    if (kIsWeb) return null;
    _ensureHandler();
    try {
      final res = await _channel.invokeMethod<dynamic>('startLocationUpdates');
      if (res is Map) {
        final lat = (res['lat'] as num?)?.toDouble();
        final lng = (res['lng'] as num?)?.toDouble();
        if (lat != null && lng != null) {
          return (lat: lat, lng: lng);
        }
      }
    } catch (e) {
      debugPrint('UserLocationService start notice: $e');
    }
    return null;
  }

  static Future<void> stopSharing() async {
    _onUpdate = null;
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<bool>('stopLocationUpdates');
    } catch (e) {
      debugPrint('UserLocationService stop notice: $e');
    }
  }
}
