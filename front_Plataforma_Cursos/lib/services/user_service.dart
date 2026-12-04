import 'package:dio/dio.dart';
import '../core/api_client.dart';
import '../models/course_summary.dart';

class UserServiceException implements Exception {
  final String message;
  final int? statusCode;

  const UserServiceException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class UserService {
  final ApiClient apiClient;

  UserService({required this.apiClient});

  Future<List<CourseSummary>> getMyCourses() async {
    try {
      final response = await apiClient.dio.get<List<dynamic>>(
        '/api/users/me/courses',
      );
      final rawList = response.data ?? const [];
      return rawList
          .whereType<Map<String, dynamic>>()
          .map(CourseSummary.fromJson)
          .toList();
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<Map<String, dynamic>> getMyAchievements() async {
    try {
      final response = await apiClient.dio.get<Map<String, dynamic>>(
        '/api/users/me/achievements',
      );
      return response.data ?? <String, dynamic>{};
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  UserServiceException _mapDioError(DioException error) {
    final statusCode = error.response?.statusCode;
    final data = error.response?.data;
    String? serverMessage;

    if (data is Map<String, dynamic>) {
      serverMessage = data['error']?.toString() ?? data['message']?.toString();
    }

    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout) {
      return const UserServiceException(
        'El servidor tardó demasiado en responder (posible inicio en frío). Intenta de nuevo.',
      );
    }

    if (error.type == DioExceptionType.connectionError) {
      return const UserServiceException(
        'No se pudo conectar con el servidor. Verifica tu conexión.',
      );
    }

    return UserServiceException(
      serverMessage ?? 'Ocurrió un error al comunicarse con el servidor.',
      statusCode: statusCode,
    );
  }
}
