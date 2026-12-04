import 'block_type.dart';
import 'card_block_content.dart';
import 'matching_block_content.dart';
import 'multiple_choice_block_content.dart';
import 'true_false_block_content.dart';
import 'video_block_content.dart';

class TextBlockContent {
  final String markdown;

  const TextBlockContent({required this.markdown});

  factory TextBlockContent.fromJson(Map<String, dynamic> json) {
    return TextBlockContent(
      markdown: json['markdown']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {'markdown': markdown};
}

class ContentBlock {
  final String id;
  final String moduleId;
  final BlockType type;
  final int orderIndex;
  final Map<String, dynamic> content;
  final bool isPublished;

  const ContentBlock({
    required this.id,
    required this.moduleId,
    required this.type,
    required this.orderIndex,
    required this.content,
    required this.isPublished,
  });

  TextBlockContent? get textContent {
    if (type != BlockType.text) return null;
    return TextBlockContent.fromJson(content);
  }

  CardBlockContent? get cardContent {
    if (type != BlockType.card) return null;
    return CardBlockContent.fromJson(content);
  }

  MultipleChoiceBlockContent? get multipleChoiceContent {
    if (type != BlockType.multipleChoice) return null;
    return MultipleChoiceBlockContent.fromJson(content);
  }

  TrueFalseBlockContent? get trueFalseContent {
    if (type != BlockType.trueFalse) return null;
    return TrueFalseBlockContent.fromJson(content);
  }

  MatchingBlockContent? get matchingContent {
    if (type != BlockType.matching) return null;
    return MatchingBlockContent.fromJson(content);
  }

  VideoBlockContent? get videoContent {
    if (type != BlockType.video) return null;
    return VideoBlockContent.fromJson(content);
  }

  factory ContentBlock.fromJson(Map<String, dynamic> json) {
    final rawContent = json['content'];
    return ContentBlock(
      id: json['id']?.toString() ?? '',
      moduleId: json['moduleId']?.toString() ?? '',
      type: BlockType.fromApiString(json['type']?.toString()),
      orderIndex: (json['orderIndex'] as num?)?.toInt() ?? 0,
      content: rawContent is Map<String, dynamic>
          ? Map<String, dynamic>.from(rawContent)
          : <String, dynamic>{},
      isPublished: json['isPublished'] == true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'moduleId': moduleId,
      'type': type.toApiString(),
      'orderIndex': orderIndex,
      'content': content,
      'isPublished': isPublished,
    };
  }

  ContentBlock copyWith({
    String? id,
    String? moduleId,
    BlockType? type,
    int? orderIndex,
    Map<String, dynamic>? content,
    bool? isPublished,
  }) {
    return ContentBlock(
      id: id ?? this.id,
      moduleId: moduleId ?? this.moduleId,
      type: type ?? this.type,
      orderIndex: orderIndex ?? this.orderIndex,
      content: content ?? Map<String, dynamic>.from(this.content),
      isPublished: isPublished ?? this.isPublished,
    );
  }
}
