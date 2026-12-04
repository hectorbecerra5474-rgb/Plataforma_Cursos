class CourseCertificate {
  final String id;
  final String certificateHash;
  final DateTime issuedAt;
  final String studentName;
  final String courseTitle;
  final String networkStatus;

  const CourseCertificate({
    required this.id,
    required this.certificateHash,
    required this.issuedAt,
    required this.studentName,
    required this.courseTitle,
    required this.networkStatus,
  });

  factory CourseCertificate.fromJson(Map<String, dynamic> json) {
    final rawDate = json['issuedAt']?.toString();
    return CourseCertificate(
      id: json['id']?.toString() ?? '',
      certificateHash: json['certificateHash']?.toString() ?? '',
      issuedAt: rawDate != null
          ? (DateTime.tryParse(rawDate)?.toLocal() ?? DateTime.now())
          : DateTime.now(),
      studentName: json['studentName']?.toString() ?? '',
      courseTitle: json['courseTitle']?.toString() ?? '',
      networkStatus: json['networkStatus']?.toString() ??
          'Simulated Ethereum SHA-256 Registry',
    );
  }
}

class CertificateVerificationResult {
  final bool verified;
  final String? certificateHash;
  final String? studentName;
  final String? courseTitle;
  final DateTime? issuedAt;
  final String? registry;
  final String? message;

  const CertificateVerificationResult({
    required this.verified,
    this.certificateHash,
    this.studentName,
    this.courseTitle,
    this.issuedAt,
    this.registry,
    this.message,
  });

  factory CertificateVerificationResult.fromJson(Map<String, dynamic> json) {
    final rawDate = json['issuedAt']?.toString();
    return CertificateVerificationResult(
      verified: json['verified'] == true,
      certificateHash: json['certificateHash']?.toString(),
      studentName: json['studentName']?.toString(),
      courseTitle: json['courseTitle']?.toString(),
      issuedAt: rawDate != null ? DateTime.tryParse(rawDate)?.toLocal() : null,
      registry: json['registry']?.toString(),
      message: json['message']?.toString(),
    );
  }
}
