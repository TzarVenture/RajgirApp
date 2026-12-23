import 'package:flutter/foundation.dart';

import '../core/api/api_client.dart';
import '../core/errors/api_exception.dart';
import '../core/storage/session_storage.dart';
import '../models/user_model.dart';

enum AuthStatus { initial, loading, authenticated, unauthenticated, error }

class AuthProvider extends ChangeNotifier {
  static final AuthProvider instance = AuthProvider._internal();
  factory AuthProvider() => instance;
  AuthProvider._internal();

  final ApiClient _api = ApiClient();

  AuthStatus _status = AuthStatus.initial;
  ApiUser? _currentUser;
  String? _errorMessage;
  bool _needsEmailVerification = false;

  AuthStatus get status => _status;
  ApiUser? get currentUser => _currentUser;
  String? get errorMessage => _errorMessage;
  bool get needsEmailVerification => _needsEmailVerification;
  bool get isAuthenticated =>
      _status == AuthStatus.authenticated && _currentUser != null;

  /// Synchronizes singleton auth state when [ApiClient] updates or clears session.
  void syncUser(ApiUser? user) {
    _currentUser = user;
    _status = user != null
        ? AuthStatus.authenticated
        : AuthStatus.unauthenticated;
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> restoreSession() async {
    _status = AuthStatus.loading;
    notifyListeners();

    try {
      final token = await SessionStorage.getAccessToken();
      if (token == null || token.isEmpty) {
        _status = AuthStatus.unauthenticated;
        notifyListeners();
        return;
      }

      // Check cached user first for instant UI response
      _currentUser = await SessionStorage.getCachedUser();
      if (_currentUser != null) {
        _status = AuthStatus.authenticated;
        notifyListeners();
      }

      // Refresh latest profile from backend
      final freshUser = await _api.getMe();
      _currentUser = freshUser;
      _status = AuthStatus.authenticated;
      _errorMessage = null;
    } catch (e) {
      if (_currentUser == null) {
        _status = AuthStatus.unauthenticated;
      }
    } finally {
      notifyListeners();
    }
  }

  Future<bool> login(String identifier, String password) async {
    _status = AuthStatus.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      final result = await _api.login(
        identifier: identifier,
        password: password,
      );
      _currentUser = result['user'] as ApiUser;
      _status = AuthStatus.authenticated;
      _errorMessage = null;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _status = AuthStatus.error;
      _errorMessage = e.message;
      notifyListeners();
      return false;
    } catch (e) {
      _status = AuthStatus.error;
      _errorMessage = 'An unexpected error occurred. Please try again.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> signup({
    required String firstName,
    required String lastName,
    required String email,
    required String mobile,
    required String password,
  }) async {
    _status = AuthStatus.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      final result = await _api.signup(
        firstName: firstName,
        lastName: lastName,
        email: email,
        mobile: mobile,
        password: password,
      );

      _needsEmailVerification = result['needsVerification'] as bool? ?? false;
      _currentUser = result['user'] as ApiUser;

      if (result['session'] != null) {
        _status = AuthStatus.authenticated;
      } else {
        _status = AuthStatus.unauthenticated;
      }

      _errorMessage = null;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _status = AuthStatus.error;
      _errorMessage = e.message;
      notifyListeners();
      return false;
    } catch (e) {
      _status = AuthStatus.error;
      _errorMessage = 'An unexpected error occurred. Please try again.';
      notifyListeners();
      return false;
    }
  }

  Future<void> refreshProfile() async {
    try {
      final user = await _api.getMe();
      _currentUser = user;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> logout() async {
    await _api.logout();
    _currentUser = null;
    _status = AuthStatus.unauthenticated;
    _errorMessage = null;
    notifyListeners();
  }

  Future<bool> forgotPassword(String email) async {
    try {
      await _api.forgotPassword(email);
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      await _api.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    }
  }
}
