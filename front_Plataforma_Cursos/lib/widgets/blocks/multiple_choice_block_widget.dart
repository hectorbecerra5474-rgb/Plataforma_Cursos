import 'package:material_ui/material_ui.dart';
import '../../models/multiple_choice_block_content.dart';

class MultipleChoiceBlockWidget extends StatefulWidget {
  final MultipleChoiceBlockContent content;

  const MultipleChoiceBlockWidget({super.key, required this.content});

  @override
  State<MultipleChoiceBlockWidget> createState() =>
      _MultipleChoiceBlockWidgetState();
}

class _MultipleChoiceBlockWidgetState extends State<MultipleChoiceBlockWidget> {
  final Set<String> _selectedIds = {};
  bool _isVerified = false;

  @override
  void didUpdateWidget(covariant MultipleChoiceBlockWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.content.question != widget.content.question ||
        oldWidget.content.options.length != widget.content.options.length) {
      _selectedIds.clear();
      _isVerified = false;
    }
  }

  void _toggleOption(String optionId) {
    if (_isVerified) return;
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
  }

  void _verify() {
    if (_selectedIds.isEmpty) return;
    setState(() => _isVerified = true);
  }

  void _retry() {
    setState(() {
      _selectedIds.clear();
      _isVerified = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isMulti = widget.content.isMultiSelect;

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
            isMulti ? 'Selecciona todas las correctas' : 'Selecciona una opción',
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

            if (_isVerified) {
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
                onTap: _isVerified ? null : () => _toggleOption(option.id),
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
                      width: isSelected || (_isVerified && option.isCorrect)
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
          if (_isVerified && widget.content.explanation.trim().isNotEmpty) ...[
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
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: _isVerified
                ? OutlinedButton.icon(
                    onPressed: _retry,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Reintentar'),
                  )
                : FilledButton(
                    onPressed: _selectedIds.isEmpty ? null : _verify,
                    child: const Text('Verificar respuesta'),
                  ),
          ),
        ],
      ),
    );
  }
}
