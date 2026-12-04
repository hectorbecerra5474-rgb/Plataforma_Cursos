import 'package:material_ui/material_ui.dart';
import '../../core/locale_controller.dart';
import '../../models/true_false_block_content.dart';

class TrueFalseBlockWidget extends StatefulWidget {
  final TrueFalseBlockContent content;
  final bool examMode;
  final bool examSubmitted;
  final bool? selectedAnswer;
  final bool? isSubmitted;
  final bool? isLocked;
  final ValueChanged<bool?>? onSelectionChanged;
  final ValueChanged<bool?>? onAnswerEvaluated;

  const TrueFalseBlockWidget({
    super.key,
    required this.content,
    this.examMode = false,
    this.examSubmitted = false,
    this.selectedAnswer,
    this.isSubmitted,
    this.isLocked,
    this.onSelectionChanged,
    this.onAnswerEvaluated,
  });

  @override
  State<TrueFalseBlockWidget> createState() => _TrueFalseBlockWidgetState();
}

class _TrueFalseBlockWidgetState extends State<TrueFalseBlockWidget>
    with AutomaticKeepAliveClientMixin {
  bool? _selectedAnswer;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _selectedAnswer = widget.selectedAnswer;
  }

  @override
  void didUpdateWidget(covariant TrueFalseBlockWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.content.question != widget.content.question ||
        oldWidget.content.correctAnswer != widget.content.correctAnswer) {
      _selectedAnswer = null;
    }
    if (widget.selectedAnswer != null) {
      _selectedAnswer = widget.selectedAnswer;
    }
  }

  void _select(bool value) {
    final submitted = widget.isSubmitted ?? widget.examSubmitted;
    final locked =
        widget.isLocked ?? (widget.examMode ? submitted : _selectedAnswer != null);
    if (locked) return;

    setState(() => _selectedAnswer = value);
    widget.onSelectionChanged?.call(value);
    widget.onAnswerEvaluated?.call(value == widget.content.correctAnswer);
  }

  void _retry() {
    setState(() => _selectedAnswer = null);
    widget.onSelectionChanged?.call(null);
    widget.onAnswerEvaluated?.call(null);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final submitted = widget.isSubmitted ?? widget.examSubmitted;
    final showResults =
        widget.examMode ? submitted : _selectedAnswer != null;
    final locked = widget.isLocked ?? showResults;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.content.question,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _OptionButton(
                  label: LocaleController.instance.strings.t('Verdadero'),
                  icon: Icons.check_circle_outline,
                  value: true,
                  selectedAnswer: _selectedAnswer,
                  correctAnswer: widget.content.correctAnswer,
                  showResults: showResults,
                  locked: locked,
                  onTap: () => _select(true),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _OptionButton(
                  label: LocaleController.instance.strings.t('Falso'),
                  icon: Icons.highlight_off,
                  value: false,
                  selectedAnswer: _selectedAnswer,
                  correctAnswer: widget.content.correctAnswer,
                  showResults: showResults,
                  locked: locked,
                  onTap: () => _select(false),
                ),
              ),
            ],
          ),
          if (showResults && widget.content.explanation.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colorScheme.secondaryContainer.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.lightbulb_outline,
                    size: 20,
                    color: colorScheme.onSecondaryContainer,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.content.explanation,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSecondaryContainer,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (!widget.examMode && _selectedAnswer != null) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: _retry,
                icon: const Icon(Icons.refresh),
                label: Text(LocaleController.instance.strings.t('Reintentar')),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _OptionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool value;
  final bool? selectedAnswer;
  final bool correctAnswer;
  final bool showResults;
  final bool locked;
  final VoidCallback onTap;

  const _OptionButton({
    required this.label,
    required this.icon,
    required this.value,
    required this.selectedAnswer,
    required this.correctAnswer,
    required this.showResults,
    required this.locked,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isSelected = selectedAnswer == value;
    final isCorrectOption = correctAnswer == value;

    Color borderColor = colorScheme.outlineVariant;
    Color? fillColor;
    Color textColor = colorScheme.onSurface;

    if (showResults) {
      if (isCorrectOption) {
        borderColor = Colors.green.shade600;
        fillColor = Colors.green.withValues(alpha: 0.12);
        textColor = Colors.green.shade800;
      } else if (isSelected) {
        borderColor = colorScheme.error;
        fillColor = colorScheme.errorContainer.withValues(alpha: 0.35);
        textColor = colorScheme.error;
      }
    } else if (isSelected) {
      borderColor = colorScheme.primary;
      fillColor = colorScheme.primaryContainer.withValues(alpha: 0.3);
      textColor = colorScheme.primary;
    }

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: locked ? null : onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        decoration: BoxDecoration(
          color: fillColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: borderColor,
            width: isSelected || (showResults && isCorrectOption) ? 1.8 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: textColor),
            const SizedBox(width: 6),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
