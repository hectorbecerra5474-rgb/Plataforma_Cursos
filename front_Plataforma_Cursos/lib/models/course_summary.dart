class CourseSummary {
  final String id;
  final String title;
  final String? description;
  final String? bannerUrl;
  final String? promoVideoUrl;
  final double price;
  final bool isPublished;
  final int totalModules;
  final int completedModules;

  const CourseSummary({
    required this.id,
    required this.title,
    this.description,
    this.bannerUrl,
    this.promoVideoUrl,
    this.price = 0.0,
    this.isPublished = false,
    this.totalModules = 0,
    this.completedModules = 0,
  });

  double get progressRatio =>
      totalModules == 0 ? 0.0 : completedModules / totalModules;

  factory CourseSummary.fromJson(Map<String, dynamic> json) {
    return CourseSummary(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? 'Curso',
      description: json['description']?.toString(),
      bannerUrl: json['bannerUrl']?.toString(),
      promoVideoUrl: json['promoVideoUrl']?.toString(),
      price: _parseDouble(json['price']),
      isPublished: json['isPublished'] == true,
      totalModules: (json['totalModules'] as num?)?.toInt() ?? 0,
      completedModules: (json['completedModules'] as num?)?.toInt() ?? 0,
    );
  }

  static double _parseDouble(dynamic raw) {
    if (raw is num) return raw.toDouble();
    if (raw is String) return double.tryParse(raw) ?? 0.0;
    return 0.0;
  }
}
