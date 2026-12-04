import 'package:dio/dio.dart';
import '../core/api_client.dart';
import '../models/course_detail.dart';
import '../models/course_module.dart';
import '../models/course_summary.dart';

class CourseServiceException implements Exception {
  final String message;
  final int? statusCode;

  const CourseServiceException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class CourseService {
  final ApiClient apiClient;

  CourseService({required this.apiClient});

  Future<List<CourseSummary>> getCourses() async {
    try {
      final response = await apiClient.dio.get<List<dynamic>>('/api/courses');
      final rawList = response.data ?? const [];
      return rawList
          .whereType<Map<String, dynamic>>()
          .map(CourseSummary.fromJson)
          .toList();
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<CourseDetail> createCourse({
    required String title,
    String? description,
    String? bannerUrl,
    String? promoVideoUrl,
    double price = 0,
  }) async {
    try {
      final response = await apiClient.dio.post<Map<String, dynamic>>(
        '/api/courses',
        data: {
          'title': title.trim(),
          'description': ?description,
          if (bannerUrl != null && bannerUrl.trim().isNotEmpty)
            'bannerUrl': bannerUrl.trim(),
          if (promoVideoUrl != null && promoVideoUrl.trim().isNotEmpty)
            'promoVideoUrl': promoVideoUrl.trim(),
          'price': price,
        },
      );
      return _parseDetail(response.data);
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<CourseDetail> getCourseDetail(String courseId) async {
    try {
      final response = await apiClient.dio.get<Map<String, dynamic>>(
        '/api/courses/$courseId',
      );
      return _parseDetail(response.data);
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<CourseDetail> updateCourse(
    String courseId,
    Map<String, dynamic> payload,
  ) async {
    try {
      final response = await apiClient.dio.put<Map<String, dynamic>>(
        '/api/courses/$courseId',
        data: payload,
      );
      return _parseDetail(response.data);
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<void> deleteCourse(String courseId) async {
    try {
      await apiClient.dio.delete<Map<String, dynamic>>(
        '/api/courses/$courseId',
      );
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<CourseModule> createModule({
    required String courseId,
    required String title,
    bool isExam = false,
    int passingScore = 100,
  }) async {
    try {
      final response = await apiClient.dio.post<Map<String, dynamic>>(
        '/api/courses/$courseId/modules',
        data: {
          'title': title.trim(),
          'isExam': isExam,
          'passingScore': passingScore,
        },
      );
      final data = response.data;
      if (data == null) {
        throw const CourseServiceException('Respuesta inválida del servidor');
      }
      return CourseModule.fromJson(data);
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<void> reorderModules(
    String courseId,
    List<String> orderedModuleIds,
  ) async {
    try {
      await apiClient.dio.patch<dynamic>(
        '/api/courses/$courseId/modules/reorder',
        data: {'orderedModuleIds': orderedModuleIds},
      );
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<void> deleteModule(String moduleId) async {
    try {
      await apiClient.dio.delete<Map<String, dynamic>>(
        '/api/modules/$moduleId',
      );
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<Map<String, dynamic>> completeModule(
    String moduleId, {
    int score = 100,
  }) async {
    try {
      final response = await apiClient.dio.post<Map<String, dynamic>>(
        '/api/modules/$moduleId/complete',
        data: {'score': score},
      );
      return response.data ?? <String, dynamic>{};
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  CourseDetail _parseDetail(Map<String, dynamic>? data) {
    if (data == null) {
      throw const CourseServiceException('Respuesta inválida del servidor');
    }
    return CourseDetail.fromJson(data);
  }

  CourseServiceException _mapDioError(DioException error) {
    final statusCode = error.response?.statusCode;
    final data = error.response?.data;
    String? serverMessage;

    if (data is Map<String, dynamic>) {
      serverMessage = data['error']?.toString() ?? data['message']?.toString();
    }

    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout) {
      return const CourseServiceException(
        'El servidor tardó demasiado en responder (posible inicio en frío). Intenta de nuevo.',
      );
    }

    if (error.type == DioExceptionType.connectionError) {
      return const CourseServiceException(
        'No se pudo conectar con el servidor. Verifica tu conexión.',
      );
    }

    return CourseServiceException(
      serverMessage ?? 'Ocurrió un error al comunicarse con el servidor.',
      statusCode: statusCode,
    );
  }
}
