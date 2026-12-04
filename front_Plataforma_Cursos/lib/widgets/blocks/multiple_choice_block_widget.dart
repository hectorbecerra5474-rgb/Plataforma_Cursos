import 'package:material_ui/material_ui.dart';
import '../../core/locale_controller.dart';
import '../../models/multiple_choice_block_content.dart';

class MultipleChoiceBlockWidget extends StatefulWidget {
  final MultipleChoiceBlockContent content;
  final bool examMode;
  final bool examSubmitted;
  final Set<String>? selectedOptionIds;
  final bool? isSubmitted;
  final bool? isLocked;
  final ValueChanged<Set<String>>? onSelectionChanged;
  final ValueChanged<bool?>? onAnswerEvaluated;

  const MultipleChoiceBlockWidget({
    super.key,
    required this.content,
    this.examMode = false,
    this.examSubmitted = false,
    this.selectedOptionIds,
    this.isSubmitted,
    this.isLocked,
    this.onSelectionChanged,
    this.onAnswerEvaluated,
  });

  @override
  State<MultipleChoiceBlockWidget> createState() =>
      _MultipleChoiceBlockWidgetState();
}

class _MultipleChoiceBlockWidgetState extends State<MultipleChoiceBlockWidget>
    with AutomaticKeepAliveClientMixin {
  final Set<String> _selectedIds = {};
  bool _isVerified = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _syncFromParent();
  }

  @override
  void didUpdateWidget(covariant MultipleChoiceBlockWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.content.question != widget.content.question ||
        oldWidget.content.options.length != widget.content.options.length) {
      _selectedIds.clear();
      _isVerified = false;
    }
    _syncFromParent();
  }

  void _syncFromParent() {
    if (widget.selectedOptionIds != null) {
      _selectedIds
        ..clear()
        ..addAll(widget.selectedOptionIds!);
    }
    if (widget.isSubmitted == true) {
      _isVerified = true;
    }
  }

  bool get _isSelectionCorrect {
    if (_selectedIds.isEmpty) return false;
    final correctIds = widget.content.options
        .where((o) => o.isCorrect)
        .map((o) => o.id)
        .toSet();
    return _selectedIds.length == correctIds.length &&
        _selectedIds.containsAll(correctIds);
  }

  void _toggleOption(String optionId) {
    final submitted = widget.isSubmitted ?? widget.examSubmitted;
    final locked =
        widget.isLocked ?? (widget.examMode ? submitted : _isVerified);
    if (locked) return;

    setState(() {
      if (widget.content.isMultiSelect) {
        if (!_selectedIds.add(optionId)) {
          _selectedIds.remove(optionId);
        }
      } else {
        _selectedIds
          ..clear()
          ..add(optionId);
      }
    });

    widget.onSelectionChanged?.call(Set<String>.from(_selectedIds));

    if (widget.examMode) {
      widget.onAnswerEvaluated?.call(
        _selectedIds.isEmpty ? null : _isSelectionCorrect,
      );
    }
  }

  void _verify() {
    if (_selectedIds.isEmpty) return;
    setState(() => _isVerified = true);
    widget.onAnswerEvaluated?.call(_isSelectionCorrect);
  }

  void _retry() {
    setState(() {
      _selectedIds.clear();
      _isVerified = false;
    });
    widget.onSelectionChanged?.call(const <String>{});
    widget.onAnswerEvaluated?.call(null);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isMulti = widget.content.isMultiSelect;
    final submitted = widget.isSubmitted ?? widget.examSubmitted;
    final showResults = widget.examMode ? submitted : _isVerified;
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
          const SizedBox(height: 4),
          Text(
            LocaleController.instance.strings.t(isMulti ? 'Selecciona todas las correctas' : 'Selecciona una opción'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          ...widget.content.options.map((option) {
            final isSelected = _selectedIds.contains(option.id);
            Color borderColor = isSelected
                ? colorScheme.primary
                : colorScheme.outlineVariant;
            Color? fillColor = isSelected
                ? colorScheme.primaryContainer.withValues(alpha: 0.28)
                : null;
            Widget? trailingIcon;

            if (showResults) {
              if (option.isCorrect) {
                borderColor = Colors.green.shade600;
                fillColor = Colors.green.withValues(alpha: 0.12);
                trailingIcon = Icon(
                  Icons.check_circle,
                  color: Colors.green.shade700,
                );
              } else if (isSelected) {
                borderColor = colorScheme.error;
                fillColor = colorScheme.errorContainer.withValues(alpha: 0.35);
                trailingIcon = Icon(Icons.cancel, color: colorScheme.error);
              }
            }

            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: locked ? null : () => _toggleOption(option.id),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: fillColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: borderColor,
                      width: isSelected || (showResults && option.isCorrect)
                          ? 1.6
                          : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isMulti
                            ? (isSelected
                                  ? Icons.check_box
                                  : Icons.check_box_outline_blank)
                            : (isSelected
                                  ? Icons.radio_button_checked
                                  : Icons.radio_button_unchecked),
                        color: borderColor,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          option.text,
                          style: theme.textTheme.bodyLarge,
                        ),
                      ),
                      ?trailingIcon,
                    ],
                  ),
                ),
              ),
            );
          }),
          if (showResults && widget.content.explanation.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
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
          if (!widget.examMode) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: _isVerified
                  ? OutlinedButton.icon(
                      onPressed: _retry,
                      icon: const Icon(Icons.refresh),
                      label: Text(LocaleController.instance.strings.t('Reintentar')),
                    )
                  : FilledButton(
                      onPressed: _selectedIds.isEmpty ? null : _verify,
                      child: Text(LocaleController.instance.strings.t('Verificar respuesta')),
                    ),
            ),
          ],
        ],
      ),
    );
  }
}
