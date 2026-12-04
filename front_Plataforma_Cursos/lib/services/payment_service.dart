import 'package:dio/dio.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import '../core/api_client.dart';

class PaymentIntentResult {
  final String clientSecret;
  final String paymentIntentId;
  final int amount;
  final String currency;

  const PaymentIntentResult({
    required this.clientSecret,
    required this.paymentIntentId,
    required this.amount,
    required this.currency,
  });

  factory PaymentIntentResult.fromJson(Map<String, dynamic> json) {
    return PaymentIntentResult(
      clientSecret: json['clientSecret']?.toString() ?? '',
      paymentIntentId: json['paymentIntentId']?.toString() ?? '',
      amount: (json['amount'] as num?)?.toInt() ?? 0,
      currency: json['currency']?.toString() ?? 'mxn',
    );
  }
}

class PaymentServiceException implements Exception {
  final String message;
  final int? statusCode;

  const PaymentServiceException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class PaymentService {
  final ApiClient apiClient;

  PaymentService({required this.apiClient});

  Future<PaymentIntentResult> createPaymentIntent(String courseId) async {
    try {
      final response = await apiClient.dio.post<Map<String, dynamic>>(
        '/api/payments/create-intent',
        data: {'courseId': courseId},
      );
      final data = response.data;
      if (data == null) {
        throw const PaymentServiceException('Respuesta vacía del servidor.');
      }
      return PaymentIntentResult.fromJson(data);
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<void> confirmPayment({
    required String paymentIntentId,
    required String courseId,
  }) async {
    try {
      await apiClient.dio.post<Map<String, dynamic>>(
        '/api/payments/confirm',
        data: {
          'paymentIntentId': paymentIntentId,
          'courseId': courseId,
        },
      );
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  /// Executes the full Stripe PaymentSheet flow and confirms the purchase on the backend.
  Future<void> purchaseCourse(String courseId) async {
    final intent = await createPaymentIntent(courseId);

    await Stripe.instance.initPaymentSheet(
      paymentSheetParameters: SetupPaymentSheetParameters(
        paymentIntentClientSecret: intent.clientSecret,
        merchantDisplayName: 'Plataforma Cursos',
      ),
    );

    await Stripe.instance.presentPaymentSheet();

    await confirmPayment(
      paymentIntentId: intent.paymentIntentId,
      courseId: courseId,
    );
  }

  PaymentServiceException _mapDioError(DioException error) {
    final statusCode = error.response?.statusCode;
    final data = error.response?.data;
    String? serverMessage;

    if (data is Map<String, dynamic>) {
      serverMessage = data['error']?.toString() ?? data['message']?.toString();
    }

    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout) {
      return const PaymentServiceException(
        'El servidor tardó demasiado en responder (posible inicio en frío). Intenta de nuevo.',
      );
    }

    if (error.type == DioExceptionType.connectionError) {
      return const PaymentServiceException(
        'No se pudo conectar con el servidor. Verifica tu conexión.',
      );
    }

    return PaymentServiceException(
      serverMessage ?? 'Ocurrió un error al procesar el pago.',
      statusCode: statusCode,
    );
  }
}
