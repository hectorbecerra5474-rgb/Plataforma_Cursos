import 'course_module.dart';

class CourseDetail {
  final String id;
  final String title;
  final String? description;
  final String? bannerUrl;
  final String? promoVideoUrl;
  final double price;
  final bool isPublished;
  final bool isPurchased;
  final String? authorId;
  final List<CourseModule> modules;

  const CourseDetail({
    required this.id,
    required this.title,
    this.description,
    this.bannerUrl,
    this.promoVideoUrl,
    this.price = 0.0,
    this.isPublished = false,
    this.isPurchased = false,
    this.authorId,
    this.modules = const [],
  });

  factory CourseDetail.fromJson(Map<String, dynamic> json) {
    final rawModules = json['modules'];
    final modules = rawModules is List
        ? rawModules
            .whereType<Map<String, dynamic>>()
            .map(CourseModule.fromJson)
            .toList()
        : <CourseModule>[];

    modules.sort((a, b) => a.orderIndex.compareTo(b.orderIndex));

    return CourseDetail(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? 'Curso',
      description: json['description']?.toString(),
      bannerUrl: json['bannerUrl']?.toString(),
      promoVideoUrl: json['promoVideoUrl']?.toString(),
      price: _parseDouble(json['price']),
      isPublished: json['isPublished'] == true,
      isPurchased: json['isPurchased'] is bool
          ? json['isPurchased'] == true
          : _parseDouble(json['price']) <= 0,
      authorId: json['authorId']?.toString(),
      modules: modules,
    );
  }

  static double _parseDouble(dynamic raw) {
    if (raw is num) return raw.toDouble();
    if (raw is String) return double.tryParse(raw) ?? 0.0;
    return 0.0;
  }
}
