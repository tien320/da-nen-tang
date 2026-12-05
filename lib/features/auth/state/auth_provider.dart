import 'package:flutter/foundation.dart';

import '../../../core/errors/api_exception.dart';
import '../data/auth_repository.dart';

enum AuthStatus { initializing, unauthenticated, authenticated, error }

class AuthProvider extends ChangeNotifier {
  AuthProvider({required AuthRepository repository}) : _repository = repository;

  final AuthRepository _repository;

  AuthStatus status = AuthStatus.initializing;
  bool isBusy = false;
  String? errorMessage;
  Map<String, dynamic> user = const {};

  Future<void> restoreSession() async {
    try {
      final token = await _repository.readToken();
      if (token == null || token.isEmpty) {
        status = AuthStatus.unauthenticated;
      } else {
        user = await _repository.currentUser();
        status = AuthStatus.authenticated;
      }
    } on ApiException catch (error) {
      if (error.code == '00281' || error.code == '00284') {
        await _repository.logout();
        status = AuthStatus.unauthenticated;
      } else {
        errorMessage = error.message;
        status = AuthStatus.error;
      }
    } catch (error) {
      errorMessage = 'Không thể khôi phục phiên đăng nhập: $error';
      status = AuthStatus.error;
    }
    notifyListeners();
  }

  Future<void> login({
    required String email,
    required String password,
  }) async {
    isBusy = true;
    errorMessage = null;
    notifyListeners();
    try {
      await _repository.login(email: email, password: password);
      user = await _repository.currentUser();
      status = AuthStatus.authenticated;
    } catch (error) {
      errorMessage = error is ApiException
          ? error.message
          : 'Đăng nhập không thành công: $error';
    } finally {
      isBusy = false;
      notifyListeners();
    }
  }

  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    isBusy = true;
    errorMessage = null;
    notifyListeners();
    try {
      await _repository.register(name: name, email: email, password: password);
      status = AuthStatus.unauthenticated;
    } catch (error) {
      errorMessage = error is ApiException
          ? error.message
          : 'Đăng ký không thành công: $error';
    } finally {
      isBusy = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    await _repository.logout();
    user = const {};
    errorMessage = null;
    status = AuthStatus.unauthenticated;
    notifyListeners();
  }

  String get displayName {
    final name = (user['fullName'] ??
            user['name'] ??
            user['username'] ??
            user['email'] ??
            '')
        .toString()
        .trim();
    return name.isEmpty ? 'Bạn' : name;
  }
}
