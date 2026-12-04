class CourseSummary {
  final String id;
  final String title;
  final String? description;
  final String? bannerUrl;
  final String? promoVideoUrl;
  final double price;
  final bool isPublished;
  final bool isPurchased;
  final int totalModules;
  final int completedModules;
  final bool isEnrolled;
  final bool isCompleted;
  final bool isPaid;

  const CourseSummary({
    required this.id,
    required this.title,
    this.description,
    this.bannerUrl,
    this.promoVideoUrl,
    this.price = 0.0,
    this.isPublished = false,
    this.isPurchased = false,
    this.totalModules = 0,
    this.completedModules = 0,
    this.isEnrolled = false,
    this.isCompleted = false,
    this.isPaid = false,
  });

  double get progressRatio =>
      totalModules == 0 ? 0.0 : completedModules / totalModules;

  factory CourseSummary.fromJson(Map<String, dynamic> json) {
    final total = (json['totalModules'] as num?)?.toInt() ?? 0;
    final completed = (json['completedModules'] as num?)?.toInt() ?? 0;
    final parsedPrice = _parseDouble(json['price']);

    return CourseSummary(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? 'Curso',
      description: json['description']?.toString(),
      bannerUrl: json['bannerUrl']?.toString(),
      promoVideoUrl: json['promoVideoUrl']?.toString(),
      price: parsedPrice,
      isPublished: json['isPublished'] == true,
      isPurchased: json['isPurchased'] is bool
          ? json['isPurchased'] == true
          : parsedPrice <= 0,
      totalModules: total,
      completedModules: completed,
      isEnrolled: json['isEnrolled'] == true,
      isCompleted: json['isCompleted'] is bool
          ? json['isCompleted'] == true
          : (total > 0 && completed >= total),
      isPaid:
          json['isPaid'] is bool ? json['isPaid'] == true : parsedPrice > 0,
    );
  }

  static double _parseDouble(dynamic raw) {
    if (raw is num) return raw.toDouble();
    if (raw is String) return double.tryParse(raw) ?? 0.0;
    return 0.0;
  }
}
