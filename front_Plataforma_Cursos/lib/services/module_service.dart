import 'package:dio/dio.dart';
import '../core/api_client.dart';
import '../core/locale_controller.dart';
import '../models/block_type.dart';
import '../models/card_block_content.dart';
import '../models/content_block.dart';
import '../models/course_module.dart';
import 'content_translator_service.dart';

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

  Future<CourseModule> getDefaultModule({
    bool publishedOnly = false,
    bool translate = true,
  }) async {
    try {
      final response = await apiClient.dio.get<Map<String, dynamic>>(
        '/api/modules/default',
        queryParameters: publishedOnly ? {'publishedOnly': 'true'} : null,
      );
      return await _parseModuleResponse(response.data, translate: translate);
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<CourseModule> getModuleById(
    String moduleId, {
    bool publishedOnly = false,
    bool translate = true,
  }) async {
    try {
      final response = await apiClient.dio.get<Map<String, dynamic>>(
        '/api/modules/$moduleId',
        queryParameters: publishedOnly ? {'publishedOnly': 'true'} : null,
      );
      return await _parseModuleResponse(response.data, translate: translate);
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<ContentBlock> createBlock(
    String moduleId,
    BlockType type,
    Map<String, dynamic> content,
  ) async {
    try {
      final response = await apiClient.dio.post<Map<String, dynamic>>(
        '/api/modules/$moduleId/blocks',
        data: {
          'type': type.toApiString(),
          'content': content,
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

  Future<ContentBlock> createTextBlock(String moduleId, String markdown) {
    return createBlock(moduleId, BlockType.text, {'markdown': markdown});
  }

  Future<ContentBlock> createCardBlock(
    String moduleId,
    CardBlockContent card,
  ) {
    return createBlock(moduleId, BlockType.card, card.toJson());
  }

  Future<List<ContentBlock>> getCourseCards(
    String moduleId, {
    bool translate = true,
  }) async {
    try {
      final response = await apiClient.dio.get<List<dynamic>>(
        '/api/modules/$moduleId/course-cards',
      );
      final rawList = response.data ?? const [];
      final maps = rawList.whereType<Map<String, dynamic>>().toList();
      final effective = await _localizeBlocks(maps, translate);
      return effective.map(ContentBlock.fromJson).toList();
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

  Future<CourseModule> publishModule(
    String moduleId, {
    bool translate = false,
  }) async {
    try {
      final response = await apiClient.dio.patch<Map<String, dynamic>>(
        '/api/modules/$moduleId/publish',
      );
      return await _parseModuleResponse(response.data, translate: translate);
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<List<Map<String, dynamic>>> _localizeBlocks(
    List<Map<String, dynamic>> blocks,
    bool translate,
  ) async {
    if (!translate || !LocaleController.instance.isEnglish) return blocks;
    return ContentTranslatorService.instance.translateBlockList(
      blocks,
      targetLang: LocaleController.instance.locale.value,
    );
  }

  Future<Map<String, dynamic>> _localizeModule(
    Map<String, dynamic> data,
    bool translate,
  ) async {
    if (!translate || !LocaleController.instance.isEnglish) return data;
    final lang = LocaleController.instance.locale.value;
    final copy =
        await ContentTranslatorService.instance.translateModuleJson(
      data,
      targetLang: lang,
    );
    final rawBlocks = copy['blocks'];
    if (rawBlocks is List) {
      copy['blocks'] =
          await ContentTranslatorService.instance.translateBlockList(
        rawBlocks,
        targetLang: lang,
      );
    }
    return copy;
  }

  Future<CourseModule> _parseModuleResponse(
    Map<String, dynamic>? data, {
    bool translate = false,
  }) async {
    if (data == null) {
      throw const ModuleServiceException('Respuesta inválida del servidor');
    }
    return CourseModule.fromJson(await _localizeModule(data, translate));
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
