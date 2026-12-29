import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../models/user_model.dart';
import '../../config/app_constants.dart';
import '../utils/race_widget.dart';

/// Local persistence manager for user session and credentials
class SessionStorage {
  static const String _keyAccessToken = 'access_token';
  static const String _keyRefreshToken = 'refresh_token';
  static const String _keyUserJson = 'cached_user';
  static const String _keyRunnerCache = 'runner_me_cache';
  static const String _keyOnboarded = 'onboarding_seen';
  static const String _keyApiUrl = 'custom_api_url';

  static Future<void> saveSession({
    required String accessToken,
    required String refreshToken,
    ApiUser? user,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyAccessToken, accessToken);
    await prefs.setString(_keyRefreshToken, refreshToken);
    if (user != null) {
      await prefs.setString(_keyUserJson, jsonEncode(user.toJson()));
    }
  }

  static Future<String?> getAccessToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyAccessToken);
  }

  static Future<String?> getRefreshToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyRefreshToken);
  }

  static Future<ApiUser?> getCachedUser() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString(_keyUserJson);
    if (jsonStr == null) return null;
    try {
      final map = jsonDecode(jsonStr) as Map<String, dynamic>;
      return ApiUser.fromJson(map);
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveUser(ApiUser user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyUserJson, jsonEncode(user.toJson()));
  }

  static Future<void> clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyAccessToken);
    await prefs.remove(_keyRefreshToken);
    await prefs.remove(_keyUserJson);
    await prefs.remove(_keyRunnerCache);
    await clearRaceWidget();
  }

  /// Last runner overview from the server, so the race pass opens without signal.
  static Future<void> saveRunnerCache(String json) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyRunnerCache, json);
  }

  static Future<String?> getRunnerCache() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyRunnerCache);
  }

  /// Whether the first-launch walkthrough was already shown on this phone.
  static Future<bool> isOnboarded() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyOnboarded) ?? false;
  }

  static Future<void> setOnboarded() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyOnboarded, true);
  }

  static Future<String> getApiBaseUrl() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_keyApiUrl);
    if (saved == null ||
        saved.isEmpty ||
        saved == 'https://api.rajgirmarathon.com/api/v1') {
      return AppConstants.defaultApiUrl;
    }
    return saved;
  }

  static Future<void> setApiBaseUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _keyApiUrl,
      url.trim().replaceAll(RegExp(r'/+$'), ''),
    );
  }
}
