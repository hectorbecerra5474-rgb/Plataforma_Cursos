import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:material_ui/material_ui.dart';

class _InlineLatexSyntax extends md.InlineSyntax {
  _InlineLatexSyntax() : super(r'(?<!\\)\$([^\$\n]+?)(?<!\\)\$');

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    final raw = match.group(1)?.trim() ?? '';
    if (raw.isEmpty) return false;
    parser.addNode(md.Element.text('latex', raw));
    return true;
  }
}

class _InlineLatexBuilder extends MarkdownElementBuilder {
  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final tex = element.textContent;
    final effectiveStyle = parentStyle ?? preferredStyle;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Math.tex(
        tex,
        mathStyle: MathStyle.text,
        textStyle: effectiveStyle,
        onErrorFallback: (_) => Text(
          '\$$tex\$',
          style: effectiveStyle?.copyWith(
            color: Theme.of(context).colorScheme.error,
          ),
        ),
      ),
    );
  }
}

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
        inlineSyntaxes: [_InlineLatexSyntax()],
        builders: {'latex': _InlineLatexBuilder()},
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
