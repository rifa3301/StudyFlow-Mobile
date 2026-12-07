import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'api_service.dart';

class SessionManager {
  static const FlutterSecureStorage _storage =
  FlutterSecureStorage();

  static const String _accessTokenKey = 'studyflow_access_token';
  static const String _refreshTokenKey = 'studyflow_refresh_token';

  // Save both authentication tokens securely.
  static Future<void> saveSession({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _storage.write(
      key: _accessTokenKey,
      value: accessToken,
    );

    await _storage.write(
      key: _refreshTokenKey,
      value: refreshToken,
    );
  }

  // Retrieve the saved access token.
  static Future<String?> getAccessToken() async {
    return await _storage.read(key: _accessTokenKey);
  }

  // Retrieve the saved refresh token.
  static Future<String?> getRefreshToken() async {
    return await _storage.read(key: _refreshTokenKey);
  }

  // Restore an existing session.
  // Refresh the access token if necessary.
  static Future<Map<String, dynamic>?> restoreSession() async {
    final refreshToken = await getRefreshToken();

    if (refreshToken == null || refreshToken.isEmpty) {
      return null;
    }

    try {
      final result = await ApiService.refreshSession(
        refreshToken: refreshToken,
      );

      final newAccessToken = result['token'] as String?;
      final newRefreshToken = result['refreshToken'] as String?;

      if (newAccessToken == null || newRefreshToken == null) {
        await clearSession();
        return null;
      }

      await saveSession(
        accessToken: newAccessToken,
        refreshToken: newRefreshToken,
      );

      final user = await ApiService.getCurrentUser(
        newAccessToken,
      );

      return {
        'token': newAccessToken,
        'refreshToken': newRefreshToken,
        'user': user,
      };
    } catch (error) {
      // Do not retain an unusable or revoked session.
      await clearSession();
      return null;
    }
  }

  // Clear both tokens after logout.
  static Future<void> clearSession() async {
    await _storage.delete(key: _accessTokenKey);
    await _storage.delete(key: _refreshTokenKey);
  }
}