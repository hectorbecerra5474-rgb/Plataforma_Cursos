import 'content_block.dart';

class CourseModule {
  final String id;
  final String courseId;
  final String title;
  final int orderIndex;
  final bool isPublished;
  final List<ContentBlock> blocks;

  const CourseModule({
    required this.id,
    required this.courseId,
    required this.title,
    required this.orderIndex,
    required this.isPublished,
    required this.blocks,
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
      'blocks': blocks.map((b) => b.toJson()).toList(),
    };
  }

  CourseModule copyWith({
    String? id,
    String? courseId,
    String? title,
    int? orderIndex,
    bool? isPublished,
    List<ContentBlock>? blocks,
  }) {
    return CourseModule(
      id: id ?? this.id,
      courseId: courseId ?? this.courseId,
      title: title ?? this.title,
      orderIndex: orderIndex ?? this.orderIndex,
      isPublished: isPublished ?? this.isPublished,
      blocks: blocks ?? List<ContentBlock>.from(this.blocks),
    );
  }
}
