import 'package:flutter/foundation.dart';

import '../models/user.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

class AuthController extends ChangeNotifier {
  AuthController(this._auth, this._api) {
    _api.onUnauthorized = _handleUnauthorized;
  }

  final AuthService _auth;
  final ApiClient _api;

  AuthStatus status = AuthStatus.unknown;
  User? user;
  String? errorMessage;
  bool busy = false;

  Future<void> restore() async {
    status = AuthStatus.unknown;
    notifyListeners();

    final session = await _auth.restoreSession();
    if (session != null) {
      user = session.user;
      status = AuthStatus.authenticated;
    } else {
      user = null;
      status = AuthStatus.unauthenticated;
    }
    notifyListeners();
  }

  Future<bool> login({required String email, required String password}) async {
    return _runAuth(() async {
      final session = await _auth.login(email: email, password: password);
      await _auth.persistSession(session);
      user = session.user;
      status = AuthStatus.authenticated;
    });
  }

  Future<bool> register({
    required String name,
    required String email,
    required String password,
  }) async {
    return _runAuth(() async {
      final session = await _auth.register(
        name: name,
        email: email,
        password: password,
      );
      await _auth.persistSession(session);
      user = session.user;
      status = AuthStatus.authenticated;
    });
  }

  Future<void> logout() async {
    busy = true;
    notifyListeners();
    try {
      await _auth.logout();
    } catch (e) {
      debugPrint('Logout error: $e');
      await _auth.clearSession();
    } finally {
      user = null;
      status = AuthStatus.unauthenticated;
      busy = false;
      notifyListeners();
    }
  }

  Future<bool> _runAuth(Future<void> Function() action) async {
    if (busy) return false;
    busy = true;
    errorMessage = null;
    notifyListeners();

    try {
      await action();
      busy = false;
      notifyListeners();
      return true;
    } on ValidationException catch (e) {
      errorMessage = e.firstMessage;
      busy = false;
      notifyListeners();
      rethrow;
    } on ApiException catch (e) {
      errorMessage = e.message;
      busy = false;
      notifyListeners();
      return false;
    } catch (e) {
      debugPrint('Auth unexpected: $e');
      errorMessage = 'Ocorreu um erro inesperado.';
      busy = false;
      notifyListeners();
      return false;
    }
  }

  void _handleUnauthorized() {
    if (status == AuthStatus.unauthenticated) return;
    _auth.clearSession();
    user = null;
    status = AuthStatus.unauthenticated;
    notifyListeners();
  }
}
