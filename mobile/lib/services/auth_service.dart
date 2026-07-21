import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/user.dart';
import 'api_client.dart';

class AuthSession {
  const AuthSession({required this.user, required this.token});

  final User user;
  final String token;
}

class AuthService {
  AuthService(this._api, {FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const _tokenKey = 'auth_token';
  static const _userKey = 'auth_user';

  final ApiClient _api;
  final FlutterSecureStorage _storage;

  Future<AuthSession> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final data = await _api.post('/register', body: {
      'name': name,
      'email': email,
      'password': password,
    });
    return _sessionFromResponse(data as Map<String, dynamic>);
  }

  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    final data = await _api.post('/login', body: {
      'email': email,
      'password': password,
    });
    return _sessionFromResponse(data as Map<String, dynamic>);
  }

  Future<void> logout() async {
    try {
      await _api.post('/logout');
    } on UnauthorizedException {
      // Já inválido
    } finally {
      await clearSession();
    }
  }

  Future<User> fetchCurrentUser() async {
    final data = await _api.get('/user');
    return User.fromJson(data as Map<String, dynamic>);
  }

  Future<AuthSession?> restoreSession() async {
    final token = await _storage.read(key: _tokenKey);
    if (token == null || token.isEmpty) return null;

    _api.setToken(token);

    try {
      final user = await fetchCurrentUser();
      await _storage.write(key: _userKey, value: jsonEncode(user.toJson()));
      return AuthSession(user: user, token: token);
    } on UnauthorizedException {
      await clearSession();
      return null;
    } catch (e) {
      debugPrint('Restore session network/error: $e');
      final raw = await _storage.read(key: _userKey);
      if (raw == null) {
        await clearSession();
        return null;
      }
      try {
        final user = User.fromJson(jsonDecode(raw) as Map<String, dynamic>);
        return AuthSession(user: user, token: token);
      } catch (_) {
        await clearSession();
        return null;
      }
    }
  }

  Future<void> persistSession(AuthSession session) async {
    _api.setToken(session.token);
    await _storage.write(key: _tokenKey, value: session.token);
    await _storage.write(
      key: _userKey,
      value: jsonEncode(session.user.toJson()),
    );
  }

  Future<void> clearSession() async {
    _api.setToken(null);
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _userKey);
  }

  AuthSession _sessionFromResponse(Map<String, dynamic> data) {
    final user = User.fromJson(data['user'] as Map<String, dynamic>);
    final token = data['token'] as String;
    return AuthSession(user: user, token: token);
  }
}
