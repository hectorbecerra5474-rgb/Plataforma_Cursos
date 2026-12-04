import 'package:dio/dio.dart';
import '../core/api_client.dart';
import '../models/certificate_model.dart';

class CertificateServiceException implements Exception {
  final String message;
  final int? statusCode;

  const CertificateServiceException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class CertificateService {
  final ApiClient apiClient;

  CertificateService({required this.apiClient});

  Future<CourseCertificate> issueOrGetCertificate(String courseId) async {
    try {
      final response = await apiClient.dio.post<Map<String, dynamic>>(
        '/api/courses/$courseId/certificate',
      );
      final certJson = response.data?['certificate'];
      if (certJson is! Map<String, dynamic>) {
        throw const CertificateServiceException(
          'Respuesta inválida del servidor al emitir certificado.',
        );
      }
      return CourseCertificate.fromJson(certJson);
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<CertificateVerificationResult> verifyCertificate(String hash) async {
    final normalized = hash.trim().toLowerCase();
    try {
      final response = await apiClient.dio.get<Map<String, dynamic>>(
        '/api/certificates/verify/${Uri.encodeComponent(normalized)}',
      );
      final data = response.data;
      if (data == null) {
        return const CertificateVerificationResult(
          verified: false,
          message: 'Certificado no encontrado o código inválido',
        );
      }
      return CertificateVerificationResult.fromJson(data);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        final data = e.response?.data;
        if (data is Map<String, dynamic>) {
          return CertificateVerificationResult.fromJson(data);
        }
        return const CertificateVerificationResult(
          verified: false,
          message: 'Certificado no encontrado o código inválido',
        );
      }
      throw _mapDioError(e);
    }
  }

  CertificateServiceException _mapDioError(DioException error) {
    final statusCode = error.response?.statusCode;
    final data = error.response?.data;
    String? serverMessage;

    if (data is Map<String, dynamic>) {
      serverMessage = data['error']?.toString() ?? data['message']?.toString();
    }

    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout) {
      return const CertificateServiceException(
        'El servidor tardó demasiado en responder (posible inicio en frío). Intenta de nuevo.',
      );
    }

    if (error.type == DioExceptionType.connectionError) {
      return const CertificateServiceException(
        'No se pudo conectar con el servidor. Verifica tu conexión.',
      );
    }

    return CertificateServiceException(
      serverMessage ?? 'Ocurrió un error al comunicarse con el servidor.',
      statusCode: statusCode,
    );
  }
}
