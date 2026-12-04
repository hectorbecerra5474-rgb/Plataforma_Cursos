import 'content_block.dart';

class CourseModule {
  final String id;
  final String courseId;
  final String title;
  final int orderIndex;
  final bool isPublished;
  final bool isExam;
  final int passingScore;
  final bool isCompleted;
  final int bestScore;
  final int blocksCount;
  final List<ContentBlock> blocks;

  const CourseModule({
    required this.id,
    required this.courseId,
    required this.title,
    required this.orderIndex,
    required this.isPublished,
    this.isExam = false,
    this.passingScore = 100,
    this.isCompleted = false,
    this.bestScore = 0,
    this.blocksCount = 0,
    this.blocks = const [],
  });

  factory CourseModule.fromJson(Map<String, dynamic> json) {
    final rawBlocks = json['blocks'];
    final blocks = rawBlocks is List
        ? rawBlocks
            .whereType<Map<String, dynamic>>()
            .map(ContentBlock.fromJson)
            .toList()
        : <ContentBlock>[];

    blocks.sort((a, b) => a.orderIndex.compareTo(b.orderIndex));

    return CourseModule(
      id: json['id']?.toString() ?? '',
      courseId: json['courseId']?.toString() ?? '',
      title: json['title']?.toString() ?? 'Módulo',
      orderIndex: (json['orderIndex'] as num?)?.toInt() ?? 0,
      isPublished: json['isPublished'] == true,
      isExam: json['isExam'] == true,
      passingScore: (json['passingScore'] as num?)?.toInt() ?? 100,
      isCompleted: json['isCompleted'] == true,
      bestScore: (json['bestScore'] as num?)?.toInt() ?? 0,
      blocksCount: (json['blocksCount'] as num?)?.toInt() ?? blocks.length,
      blocks: blocks,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'courseId': courseId,
      'title': title,
      'orderIndex': orderIndex,
      'isPublished': isPublished,
      'isExam': isExam,
      'passingScore': passingScore,
      'isCompleted': isCompleted,
      'bestScore': bestScore,
      'blocksCount': blocksCount,
      'blocks': blocks.map((b) => b.toJson()).toList(),
    };
  }

  CourseModule copyWith({
    String? id,
    String? courseId,
    String? title,
    int? orderIndex,
    bool? isPublished,
    bool? isExam,
    int? passingScore,
    bool? isCompleted,
    int? bestScore,
    int? blocksCount,
    List<ContentBlock>? blocks,
  }) {
    return CourseModule(
      id: id ?? this.id,
      courseId: courseId ?? this.courseId,
      title: title ?? this.title,
      orderIndex: orderIndex ?? this.orderIndex,
      isPublished: isPublished ?? this.isPublished,
      isExam: isExam ?? this.isExam,
      passingScore: passingScore ?? this.passingScore,
      isCompleted: isCompleted ?? this.isCompleted,
      bestScore: bestScore ?? this.bestScore,
      blocksCount: blocksCount ?? this.blocksCount,
      blocks: blocks ?? List<ContentBlock>.from(this.blocks),
    );
  }
}
