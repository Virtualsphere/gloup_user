import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tressy/core/constants/api_routes.dart';
import 'package:tressy/core/di/injection_container.dart';
import 'package:tressy/core/network/dio_client.dart';

/// Server-controlled release switches (`GET /user/app/v2/config`).
///
/// Everything defaults to off: until the server says otherwise the app hides what the
/// current partner app cannot honour. The last value is cached so a cold start offline
/// keeps the previous decision.
abstract final class FeatureFlags {
  static const _keyPartnerV2Ready = 'feature_partner_v2_ready';

  static bool _partnerV2Ready = false;

  /// True once the new partner app has shipped. Gates the Service PIN, the reschedule
  /// fee/limit text and the salon-cancelled refund promise.
  static bool get partnerV2Ready => _partnerV2Ready;

  /// Loads the cached value, then refreshes from the server without blocking startup.
  static Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _partnerV2Ready = prefs.getBool(_keyPartnerV2Ready) ?? false;
    } catch (_) {}
  }

  static Future<void> refresh() async {
    try {
      final response = await sl<DioClient>().get(ApiRoutes.appConfig);
      final body = response.data;
      if (body is! Map) return;
      final payload = body['data'];
      if (payload is! Map) return;
      final features = payload['features'];
      if (features is! Map) return;
      _partnerV2Ready = features['partnerV2Ready'] == true;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyPartnerV2Ready, _partnerV2Ready);
    } catch (e) {
      debugPrint('FeatureFlags.refresh failed: $e');
    }
  }

  @visibleForTesting
  static void setForTest({bool partnerV2Ready = false}) {
    _partnerV2Ready = partnerV2Ready;
  }
}
