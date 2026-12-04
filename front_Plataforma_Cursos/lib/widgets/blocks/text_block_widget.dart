import 'package:material_ui/material_ui.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';

class TextBlockWidget extends StatelessWidget {
  final String markdown;

  const TextBlockWidget({super.key, required this.markdown});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    return SizedBox(
      width: double.infinity,
      child: MarkdownBody(
        data: markdown,
        selectable: true,
        shrinkWrap: true,
        styleSheet: MarkdownStyleSheet(
          h1: textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: colorScheme.onSurface,
          ),
          h2: textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
            color: colorScheme.onSurface,
          ),
          h3: textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: colorScheme.onSurface,
          ),
          p: textTheme.bodyLarge?.copyWith(
            height: 1.55,
            color: colorScheme.onSurface,
          ),
          listBullet: textTheme.bodyLarge?.copyWith(
            color: colorScheme.primary,
          ),
          code: textTheme.bodyMedium?.copyWith(
            fontFamily: 'monospace',
            backgroundColor: colorScheme.surfaceContainerHighest,
            color: colorScheme.onSurfaceVariant,
          ),
          codeblockDecoration: BoxDecoration(
            color: colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colorScheme.outlineVariant),
          ),
          codeblockPadding: const EdgeInsets.all(14),
          blockquoteDecoration: BoxDecoration(
            color: colorScheme.primaryContainer.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(8),
            border: Border(
              left: BorderSide(color: colorScheme.primary, width: 4),
            ),
          ),
          blockquotePadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 10,
          ),
        ),
      ),
    );
  }
}
