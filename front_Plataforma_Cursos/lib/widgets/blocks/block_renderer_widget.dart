import 'package:material_ui/material_ui.dart';
import '../../models/block_type.dart';
import '../../models/content_block.dart';
import 'card_block_widget.dart';
import 'text_block_widget.dart';
import 'unsupported_block_widget.dart';

class BlockRendererWidget extends StatelessWidget {
  final ContentBlock block;

  const BlockRendererWidget({super.key, required this.block});

  @override
  Widget build(BuildContext context) {
    switch (block.type) {
      case BlockType.text:
        final markdown = block.textContent?.markdown ?? '';
        return TextBlockWidget(markdown: markdown);
      case BlockType.card:
        final card = block.cardContent;
        if (card == null) {
          return UnsupportedBlockWidget(block: block);
        }
        return CardBlockWidget(card: card);
      case BlockType.multipleChoice:
      case BlockType.trueFalse:
      case BlockType.matching:
      case BlockType.build:
      case BlockType.video:
        return UnsupportedBlockWidget(block: block);
    }
  }
}
