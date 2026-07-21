import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

const String kApiBaseUrl = 'http://10.0.2.2:8000/api';

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class UnauthorizedException extends ApiException {
  UnauthorizedException([super.message = 'Sessão expirada. Faça login novamente.'])
      : super(statusCode: 401);
}

class ValidationException extends ApiException {
  ValidationException(this.errors, {String? message})
      : super(message ?? 'Dados inválidos.', statusCode: 422);

  final Map<String, List<String>> errors;

  String? firstErrorFor(String field) {
    final list = errors[field];
    if (list == null || list.isEmpty) return null;
    return list.first;
  }

  String get firstMessage {
    for (final list in errors.values) {
      if (list.isNotEmpty) return list.first;
    }
    return message;
  }
}

class ApiClient {
  ApiClient({
    http.Client? httpClient,
    this.baseUrl = kApiBaseUrl,
  }) : _http = httpClient ?? http.Client();

  final http.Client _http;
  final String baseUrl;

  String? _token;
  VoidCallback? onUnauthorized;

  bool _handlingUnauthorized = false;

  void setToken(String? token) => _token = token;

  String? get token => _token;

  Map<String, String> _headers({bool jsonBody = false}) {
    return {
      'Accept': 'application/json',
      if (jsonBody) 'Content-Type': 'application/json',
      if (_token != null && _token!.isNotEmpty)
        'Authorization': 'Bearer $_token',
    };
  }

  Uri _uri(String path, [Map<String, String>? query]) {
    final normalized = path.startsWith('/') ? path : '/$path';
    return Uri.parse('$baseUrl$normalized').replace(queryParameters: query);
  }

  Future<dynamic> get(String path, {Map<String, String>? query}) {
    return _send(() => _http.get(_uri(path, query), headers: _headers()));
  }

  Future<dynamic> post(String path, {Object? body}) {
    return _send(
      () => _http.post(
        _uri(path),
        headers: _headers(jsonBody: body != null),
        body: body == null ? null : jsonEncode(body),
      ),
    );
  }

  Future<dynamic> put(String path, {Object? body}) {
    return _send(
      () => _http.put(
        _uri(path),
        headers: _headers(jsonBody: body != null),
        body: body == null ? null : jsonEncode(body),
      ),
    );
  }

  Future<dynamic> delete(String path) {
    return _send(() => _http.delete(_uri(path), headers: _headers()));
  }

  Future<dynamic> _send(Future<http.Response> Function() request) async {
    try {
      final response = await request().timeout(const Duration(seconds: 20));
      return _handleResponse(response);
    } on SocketException {
      throw ApiException('Falha de conexão. Verifique sua internet.');
    } on TimeoutException {
      throw ApiException('Tempo esgotado. Tente novamente.');
    } on http.ClientException {
      throw ApiException('Falha de conexão. Verifique sua internet.');
    }
  }

  dynamic _handleResponse(http.Response response) {
    final status = response.statusCode;

    if (status == 204) return null;

    dynamic decoded;
    if (response.body.isNotEmpty) {
      try {
        decoded = jsonDecode(response.body);
      } catch (_) {
        throw ApiException(
          'Resposta inesperada do servidor.',
          statusCode: status,
        );
      }
    }

    if (status == 401) {
      _notifyUnauthorized();
      throw UnauthorizedException(
        _messageFromBody(decoded) ?? 'Sessão expirada. Faça login novamente.',
      );
    }

    if (status == 422 && decoded is Map<String, dynamic>) {
      final errorsRaw = decoded['errors'];
      final errors = <String, List<String>>{};
      if (errorsRaw is Map) {
        for (final entry in errorsRaw.entries) {
          final value = entry.value;
          if (value is List) {
            errors[entry.key.toString()] =
                value.map((e) => e.toString()).toList();
          } else if (value != null) {
            errors[entry.key.toString()] = [value.toString()];
          }
        }
      }
      throw ValidationException(
        errors,
        message: decoded['message']?.toString(),
      );
    }

    if (status >= 200 && status < 300) {
      return decoded;
    }

    final message = _messageFromBody(decoded) ??
        switch (status) {
          403 => 'Você não tem permissão para esta ação.',
          404 => 'Recurso não encontrado.',
          >= 500 => 'Erro interno do servidor. Tente novamente.',
          _ => 'Ocorreu um erro inesperado.',
        };

    debugPrint('API error $status: ${response.body}');
    throw ApiException(message, statusCode: status);
  }

  String? _messageFromBody(dynamic decoded) {
    if (decoded is Map && decoded['message'] != null) {
      return decoded['message'].toString();
    }
    return null;
  }

  void _notifyUnauthorized() {
    if (_handlingUnauthorized) return;
    _handlingUnauthorized = true;
    onUnauthorized?.call();

    scheduleMicrotask(() => _handlingUnauthorized = false);
  }

  void dispose() {
    _http.close();
  }
}
