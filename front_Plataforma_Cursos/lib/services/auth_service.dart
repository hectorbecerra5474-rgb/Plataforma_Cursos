import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../core/api_client.dart';

class AuthUser {
  final String id;
  final String username;
  final String role;

  const AuthUser({
    required this.id,
    required this.username,
    required this.role,
  });

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    return AuthUser(
      id: json['id']?.toString() ?? '',
      username: json['username']?.toString() ?? '',
      role: json['role']?.toString() ?? 'student',
    );
  }
}

class AuthException implements Exception {
  final String message;
  final int? statusCode;

  const AuthException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class AuthService {
  final ApiClient _apiClient;
  final FlutterSecureStorage _storage;

  AuthService({ApiClient? apiClient, FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage(),
        _apiClient = apiClient ?? ApiClient(storage: storage);

  Future<AuthUser> login({
    required String username,
    required String password,
  }) async {
    try {
      final response = await _apiClient.dio.post<Map<String, dynamic>>(
        '/api/auth/login',
        data: {
          'username': username.trim(),
          'password': password,
        },
      );
      return await _handleAuthResponse(response.data);
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<AuthUser> register({
    required String username,
    required String password,
  }) async {
    try {
      final response = await _apiClient.dio.post<Map<String, dynamic>>(
        '/api/auth/register',
        data: {
          'username': username.trim(),
          'password': password,
        },
      );
      return await _handleAuthResponse(response.data);
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<AuthUser?> getCurrentUser() async {
    final token = await _storage.read(key: ApiClient.tokenStorageKey);
    if (token == null || token.isEmpty) {
      return null;
    }

    try {
      final response = await _apiClient.dio.get<Map<String, dynamic>>(
        '/api/auth/me',
      );
      final userJson = response.data?['user'];
      if (userJson is Map<String, dynamic>) {
        return AuthUser.fromJson(userJson);
      }
      return null;
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await _storage.delete(key: ApiClient.tokenStorageKey);
        return null;
      }
      throw _mapDioError(e);
    }
  }

  Future<void> logout() async {
    await _storage.delete(key: ApiClient.tokenStorageKey);
  }

  Future<Map<String, dynamic>> updateUsername(String newUsername) async {
    try {
      final response = await _apiClient.dio.patch<Map<String, dynamic>>(
        '/api/auth/profile',
        data: {'username': newUsername.trim()},
      );
      return response.data ?? <String, dynamic>{};
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      await _apiClient.dio.patch<Map<String, dynamic>>(
        '/api/auth/password',
        data: {
          'currentPassword': currentPassword,
          'newPassword': newPassword,
        },
      );
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<AuthUser> _handleAuthResponse(Map<String, dynamic>? data) async {
    final token = data?['token']?.toString();
    final userJson = data?['user'];

    if (token == null || token.isEmpty || userJson is! Map<String, dynamic>) {
      throw const AuthException('Respuesta inválida del servidor');
    }

    await _storage.write(key: ApiClient.tokenStorageKey, value: token);
    return AuthUser.fromJson(userJson);
  }

  AuthException _mapDioError(DioException error) {
    final statusCode = error.response?.statusCode;
    final data = error.response?.data;
    String? serverMessage;

    if (data is Map<String, dynamic>) {
      serverMessage = data['error']?.toString() ?? data['message']?.toString();
    }

    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout) {
      return const AuthException(
        'El servidor tardó demasiado en responder. Intenta de nuevo.',
      );
    }

    if (error.type == DioExceptionType.connectionError) {
      return const AuthException(
        'No se pudo conectar con el servidor. Verifica tu conexión.',
      );
    }

    if (statusCode == 409) {
      return AuthException(
        serverMessage ?? 'El nombre de usuario ya existe',
        statusCode: 409,
      );
    }

    if (statusCode == 401) {
      return AuthException(
        serverMessage ?? 'Credenciales inválidas',
        statusCode: 401,
      );
    }

    return AuthException(
      serverMessage ?? 'Ocurrió un error inesperado. Intenta nuevamente.',
      statusCode: statusCode,
    );
  }
}
