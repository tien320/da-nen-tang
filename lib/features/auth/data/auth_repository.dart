import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/network/api_client.dart';

class AuthRepository {
  const AuthRepository({
    required ApiClient apiClient,
    required FlutterSecureStorage storage,
  })  : _api = apiClient,
        _storage = storage;

  final ApiClient _api;
  final FlutterSecureStorage _storage;

  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    // TODO(API): POST /user/register/ — confirm the registration contract with the backend.
    await _api.postData(
      'user/register/',
      data: {
        'name': name,
        'email': email,
        'password': password,
      },
    );
  }

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final data = await _api.postData(
      'user/login/',
      data: {'email': email, 'password': password},
    );
    final payload = _toMap(data);
    final token = data is String ? data : _readToken(payload);
    if (token == null || token.isEmpty) {
      throw const FormatException(
        'Đăng nhập thành công nhưng máy chủ không trả về access token.',
      );
    }

    await _storage.write(key: ApiClient.accessTokenKey, value: token);
    return payload;
  }

  Future<Map<String, dynamic>> currentUser() async {
    final data = await _api.getData('user/');
    final userData = _toMap(data);
    final nestedUser = _toMap(userData['user']);
    if (nestedUser.isNotEmpty) return nestedUser;
    if (userData.isNotEmpty) return userData;
    throw const FormatException('Thông tin người dùng trả về không hợp lệ.');
  }

  // TODO(API): POST /user/verify-email/ — confirm the verification payload.
  Future<void> verifyEmail({
    required String email,
    required String code,
  }) async {
    await _api.postData(
      'user/verify-email/',
      data: {'email': email, 'code': code},
    );
  }

  // TODO(API): POST /user/verification/resend/ — confirm the resend contract.
  Future<void> resendVerificationCode({required String email}) async {
    await _api.postData(
      'user/verification/resend/',
      data: {'email': email},
    );
  }

  // TODO(API): PUT /user/ — confirm editable profile fields.
  Future<void> updateProfile({
    required String name,
    String? email,
    String? avatarUrl,
  }) async {
    await _api.putData(
      'user/',
      data: {
        'name': name,
        if (email != null) 'email': email,
        if (avatarUrl != null) 'avatarUrl': avatarUrl,
      },
    );
  }

  // TODO(API): PUT /user/password/ — confirm password-change contract.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await _api.putData(
      'user/password/',
      data: {
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      },
    );
  }

  // TODO(API): DELETE /user/ — confirm account-deletion contract.
  Future<void> deleteAccount() async {
    await _api.deleteData('user/');
    await logout();
  }

  Future<String?> readToken() => _storage.read(key: ApiClient.accessTokenKey);

  Future<void> logout() => _storage.delete(key: ApiClient.accessTokenKey);

  String? _readToken(Map<String, dynamic> data) {
    final rawNested = data['tokens'] ?? data['token'];
    final nested = _toMap(rawNested);
    final candidate = data['accessToken'] ??
        data['access_token'] ??
        data['access'] ??
        nested['accessToken'] ??
        nested['access_token'] ??
        nested['access'] ??
        (data['token'] is String ? data['token'] : null);
    return candidate?.toString();
  }

  Map<String, dynamic> _toMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    return const {};
  }
}
