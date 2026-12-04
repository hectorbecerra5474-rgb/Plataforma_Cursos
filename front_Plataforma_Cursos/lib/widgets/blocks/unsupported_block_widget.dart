import 'package:material_ui/material_ui.dart';
import '../../core/locale_controller.dart';
import '../../models/content_block.dart';

class UnsupportedBlockWidget extends StatelessWidget {
  final ContentBlock block;

  const UnsupportedBlockWidget({super.key, required this.block});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(
            Icons.extension_outlined,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '${LocaleController.instance.strings.t('Bloque tipo')} "${block.type.displayLabel}" — ${LocaleController.instance.strings.t('Próximamente')}',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
