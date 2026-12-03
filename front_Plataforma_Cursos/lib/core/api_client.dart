import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class ApiClient {
  static const String tokenStorageKey = 'jwt_token';

  final Dio dio;
  final FlutterSecureStorage storage;
  final VoidCallback? onUnauthorized;

  ApiClient({
    FlutterSecureStorage? storage,
    this.onUnauthorized,
    Dio? dio,
  })  : storage = storage ?? const FlutterSecureStorage(),
        dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: _resolveBaseUrl(),
                // Render free tier can take ~30s to wake up from inactivity
                connectTimeout: const Duration(seconds: 40),
                receiveTimeout: const Duration(seconds: 40),
                headers: {
                  'Content-Type': 'application/json',
                  'Accept': 'application/json',
                },
              ),
            ) {
    this.dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await this.storage.read(key: tokenStorageKey);
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          final statusCode = error.response?.statusCode;
          final path = error.requestOptions.path;
          final isAuthEndpoint =
              path.contains('/api/auth/login') ||
              path.contains('/api/auth/register');

          if (statusCode == 401 && !isAuthEndpoint) {
            await this.storage.delete(key: tokenStorageKey);
            onUnauthorized?.call();
          }
          handler.next(error);
        },
      ),
    );
  }

  static String _resolveBaseUrl() {
    final raw = dotenv.isInitialized ? dotenv.env['API_URL'] : null;
    if (raw == null || raw.trim().isEmpty) {
      return 'http://localhost:3000';
    }
    return raw.trim().replaceAll(RegExp(r'/+$'), '');
  }
}
