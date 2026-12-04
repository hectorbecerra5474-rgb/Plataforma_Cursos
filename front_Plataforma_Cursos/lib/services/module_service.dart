import 'package:dio/dio.dart';
import '../core/api_client.dart';
import '../models/card_block_content.dart';
import '../models/content_block.dart';
import '../models/course_module.dart';

class ModuleServiceException implements Exception {
  final String message;
  final int? statusCode;

  const ModuleServiceException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class ModuleService {
  final ApiClient apiClient;

  ModuleService({required this.apiClient});

  Future<CourseModule> getDefaultModule({bool publishedOnly = false}) async {
    try {
      final response = await apiClient.dio.get<Map<String, dynamic>>(
        '/api/modules/default',
        queryParameters: publishedOnly ? {'publishedOnly': 'true'} : null,
      );
      return _parseModuleResponse(response.data);
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<CourseModule> getModuleById(
    String moduleId, {
    bool publishedOnly = false,
  }) async {
    try {
      final response = await apiClient.dio.get<Map<String, dynamic>>(
        '/api/modules/$moduleId',
        queryParameters: publishedOnly ? {'publishedOnly': 'true'} : null,
      );
      return _parseModuleResponse(response.data);
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<ContentBlock> createTextBlock(String moduleId, String markdown) async {
    try {
      final response = await apiClient.dio.post<Map<String, dynamic>>(
        '/api/modules/$moduleId/blocks',
        data: {
          'type': 'TEXT',
          'content': {'markdown': markdown},
        },
      );
      final data = response.data;
      if (data == null) {
        throw const ModuleServiceException('Respuesta vacía del servidor');
      }
      return ContentBlock.fromJson(data);
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<ContentBlock> createCardBlock(
    String moduleId,
    CardBlockContent card,
  ) async {
    try {
      final response = await apiClient.dio.post<Map<String, dynamic>>(
        '/api/modules/$moduleId/blocks',
        data: {
          'type': 'CARD',
          'content': card.toJson(),
        },
      );
      final data = response.data;
      if (data == null) {
        throw const ModuleServiceException('Respuesta vacía del servidor');
      }
      return ContentBlock.fromJson(data);
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<List<ContentBlock>> getCourseCards(String moduleId) async {
    try {
      final response = await apiClient.dio.get<List<dynamic>>(
        '/api/modules/$moduleId/course-cards',
      );
      final rawList = response.data ?? const [];
      return rawList
          .whereType<Map<String, dynamic>>()
          .map(ContentBlock.fromJson)
          .toList();
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<ContentBlock> updateBlockContent(
    String blockId,
    Map<String, dynamic> content,
  ) async {
    try {
      final response = await apiClient.dio.put<Map<String, dynamic>>(
        '/api/blocks/$blockId',
        data: {'content': content},
      );
      final data = response.data;
      if (data == null) {
        throw const ModuleServiceException('Respuesta vacía del servidor');
      }
      return ContentBlock.fromJson(data);
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<void> deleteBlock(String blockId) async {
    try {
      await apiClient.dio.delete<Map<String, dynamic>>(
        '/api/blocks/$blockId',
      );
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<CourseModule> publishModule(String moduleId) async {
    try {
      final response = await apiClient.dio.patch<Map<String, dynamic>>(
        '/api/modules/$moduleId/publish',
      );
      return _parseModuleResponse(response.data);
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  CourseModule _parseModuleResponse(Map<String, dynamic>? data) {
    if (data == null) {
      throw const ModuleServiceException('Respuesta inválida del servidor');
    }
    return CourseModule.fromJson(data);
  }

  ModuleServiceException _mapDioError(DioException error) {
    final statusCode = error.response?.statusCode;
    final data = error.response?.data;
    String? serverMessage;

    if (data is Map<String, dynamic>) {
      serverMessage = data['error']?.toString() ?? data['message']?.toString();
    }

    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout) {
      return const ModuleServiceException(
        'El servidor tardó demasiado en responder (posible inicio en frío). Intenta de nuevo.',
      );
    }

    if (error.type == DioExceptionType.connectionError) {
      return const ModuleServiceException(
        'No se pudo conectar con el servidor. Verifica tu conexión.',
      );
    }

    switch (statusCode) {
      case 400:
        return ModuleServiceException(
          serverMessage ?? 'Datos inválidos en la solicitud.',
          statusCode: 400,
        );
      case 401:
        return ModuleServiceException(
          serverMessage ?? 'Tu sesión expiró. Inicia sesión nuevamente.',
          statusCode: 401,
        );
      case 404:
        return ModuleServiceException(
          serverMessage ?? 'No se encontró el módulo o bloque solicitado.',
          statusCode: 404,
        );
      case 500:
        return ModuleServiceException(
          serverMessage ?? 'Error interno en el servidor.',
          statusCode: 500,
        );
      default:
        return ModuleServiceException(
          serverMessage ?? 'Ocurrió un error al comunicarse con el servidor.',
          statusCode: statusCode,
        );
    }
  }
}
