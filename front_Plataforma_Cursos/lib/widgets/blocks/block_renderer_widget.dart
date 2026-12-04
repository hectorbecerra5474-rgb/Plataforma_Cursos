import 'package:material_ui/material_ui.dart';
import '../../models/block_type.dart';
import '../../models/content_block.dart';
import 'card_block_widget.dart';
import 'matching_block_widget.dart';
import 'multiple_choice_block_widget.dart';
import 'text_block_widget.dart';
import 'true_false_block_widget.dart';
import 'unsupported_block_widget.dart';
import 'video_block_widget.dart';

class BlockRendererWidget extends StatelessWidget {
  final ContentBlock block;
  final bool examMode;
  final bool examSubmitted;
  final ValueChanged<bool?>? onAnswerEvaluated;

  const BlockRendererWidget({
    super.key,
    required this.block,
    this.examMode = false,
    this.examSubmitted = false,
    this.onAnswerEvaluated,
  });

  @override
  Widget build(BuildContext context) {
    switch (block.type) {
      case BlockType.text:
        return TextBlockWidget(
          markdown: block.textContent?.markdown ?? '',
        );
      case BlockType.card:
        final card = block.cardContent;
        if (card == null) return UnsupportedBlockWidget(block: block);
        return CardBlockWidget(card: card);
      case BlockType.multipleChoice:
        final mc = block.multipleChoiceContent;
        if (mc == null) return UnsupportedBlockWidget(block: block);
        return MultipleChoiceBlockWidget(
          content: mc,
          examMode: examMode,
          examSubmitted: examSubmitted,
          onAnswerEvaluated: onAnswerEvaluated,
        );
      case BlockType.trueFalse:
        final tf = block.trueFalseContent;
        if (tf == null) return UnsupportedBlockWidget(block: block);
        return TrueFalseBlockWidget(
          content: tf,
          examMode: examMode,
          examSubmitted: examSubmitted,
          onAnswerEvaluated: onAnswerEvaluated,
        );
      case BlockType.matching:
        final matching = block.matchingContent;
        if (matching == null) return UnsupportedBlockWidget(block: block);
        return MatchingBlockWidget(
          content: matching,
          examMode: examMode,
          examSubmitted: examSubmitted,
          onAnswerEvaluated: onAnswerEvaluated,
        );
      case BlockType.video:
        final video = block.videoContent;
        if (video == null) return UnsupportedBlockWidget(block: block);
        return VideoBlockWidget(content: video);
      case BlockType.build:
        return UnsupportedBlockWidget(block: block);
    }
  }
}
