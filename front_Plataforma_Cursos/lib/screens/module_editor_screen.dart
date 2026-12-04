import 'package:material_ui/material_ui.dart';
import '../models/block_type.dart';
import '../models/content_block.dart';
import '../models/course_module.dart';
import '../services/module_service.dart';
import '../widgets/blocks/block_renderer_widget.dart';
import '../widgets/blocks/text_block_widget.dart';

class ModuleEditorScreen extends StatefulWidget {
  final String moduleId;
  final ModuleService moduleService;

  const ModuleEditorScreen({
    super.key,
    required this.moduleId,
    required this.moduleService,
  });

  @override
  State<ModuleEditorScreen> createState() => _ModuleEditorScreenState();
}

class _ModuleEditorScreenState extends State<ModuleEditorScreen> {
  CourseModule? _module;
  bool _isLoading = true;
  bool _isPublishing = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadModule();
  }

  Future<void> _loadModule() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final module = await widget.moduleService.getModuleById(
        widget.moduleId,
        publishedOnly: false,
      );
      if (!mounted) return;
      setState(() {
        _module = module;
        _isLoading = false;
      });
    } on ModuleServiceException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'No se pudo cargar el módulo para edición.';
        _isLoading = false;
      });
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
        ),
      );
  }

  Future<void> _publishModule() async {
    if (_isPublishing || _module == null) return;
    setState(() => _isPublishing = true);

    try {
      final updated = await widget.moduleService.publishModule(widget.moduleId);
      if (!mounted) return;
      setState(() {
        _module = updated;
        _isPublishing = false;
      });
      _showSnackBar('Módulo publicado correctamente.');
    } on ModuleServiceException catch (e) {
      if (!mounted) return;
      setState(() => _isPublishing = false);
      _showSnackBar(e.message, isError: true);
    }
  }

  Future<void> _openAddBlockSelector() async {
    final selectedType = await showModalBottomSheet<BlockType>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Seleccionar tipo de bloque',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 12),
                ...BlockType.values.map((type) {
                  final isText = type == BlockType.text;
                  return ListTile(
                    leading: Icon(
                      isText ? Icons.notes_rounded : Icons.extension_outlined,
                    ),
                    title: Text(
                      isText ? 'Texto (Markdown)' : type.displayLabel,
                    ),
                    trailing: isText
                        ? const Icon(Icons.chevron_right)
                        : const Chip(label: Text('Próximamente')),
                    enabled: isText,
                    onTap: isText ? () => Navigator.pop(context, type) : null,
                  );
                }),
              ],
            ),
          ),
        );
      },
    );

    if (selectedType == BlockType.text && mounted) {
      await _openTextBlockEditor();
    }
  }

  Future<void> _openTextBlockEditor({ContentBlock? existingBlock}) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _TextBlockEditorSheet(
        moduleId: widget.moduleId,
        moduleService: widget.moduleService,
        existingBlock: existingBlock,
      ),
    );

    if (saved == true && mounted) {
      await _loadModule();
      _showSnackBar(
        existingBlock == null
            ? 'Bloque guardado como borrador.'
            : 'Bloque actualizado como borrador.',
      );
    }
  }

  Future<void> _confirmDeleteBlock(ContentBlock block) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar bloque'),
        content: Text(
          '¿Seguro que deseas eliminar el bloque #${block.orderIndex + 1}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await widget.moduleService.deleteBlock(block.id);
      if (!mounted) return;
      await _loadModule();
      _showSnackBar('Bloque eliminado.');
    } on ModuleServiceException catch (e) {
      _showSnackBar(e.message, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_module != null ? 'Editar: ${_module!.title}' : 'Edición Módulo'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: (_isLoading || _isPublishing || _module == null)
                  ? null
                  : _publishModule,
              icon: _isPublishing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.publish_rounded),
              label: const Text('Publicar módulo'),
            ),
          ),
        ],
      ),
      floatingActionButton: (_isLoading || _module == null)
          ? null
          : FloatingActionButton.extended(
              onPressed: _openAddBlockSelector,
              icon: const Icon(Icons.add),
              label: const Text('Agregar bloque'),
            ),
      body: _buildBody(theme),
    );
  }

  Widget _buildBody(ThemeData theme) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_errorMessage!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _loadModule,
                child: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
    }

    final blocks = _module?.blocks ?? const [];

    if (blocks.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Este módulo no tiene bloques aún.\nPulsa "+ Agregar bloque" para crear el primero.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge,
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadModule,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        itemCount: blocks.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final block = blocks[index];
          return Card(
            elevation: 1,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Text(
                        '#${block.orderIndex + 1}',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Chip(
                        label: Text(block.type.displayLabel),
                        visualDensity: VisualDensity.compact,
                      ),
                      const SizedBox(width: 8),
                      _StatusChip(isPublished: block.isPublished),
                      const Spacer(),
                      if (block.type == BlockType.text)
                        IconButton(
                          tooltip: 'Editar bloque',
                          onPressed: () =>
                              _openTextBlockEditor(existingBlock: block),
                          icon: const Icon(Icons.edit),
                        ),
                      IconButton(
                        tooltip: 'Eliminar bloque',
                        onPressed: () => _confirmDeleteBlock(block),
                        icon: Icon(
                          Icons.delete_outline,
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  BlockRendererWidget(block: block),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final bool isPublished;

  const _StatusChip({required this.isPublished});

  @override
  Widget build(BuildContext context) {
    final backgroundColor = isPublished
        ? Colors.green.withValues(alpha: 0.15)
        : Colors.amber.withValues(alpha: 0.2);
    final foregroundColor =
        isPublished ? Colors.green.shade800 : Colors.amber.shade900;

    return Chip(
      label: Text(
        isPublished ? 'Publicado' : 'Borrador',
        style: TextStyle(
          color: foregroundColor,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
      backgroundColor: backgroundColor,
      side: BorderSide(color: foregroundColor.withValues(alpha: 0.3)),
      visualDensity: VisualDensity.compact,
    );
  }
}

enum _EditorTab { write, preview }

class _TextBlockEditorSheet extends StatefulWidget {
  final String moduleId;
  final ModuleService moduleService;
  final ContentBlock? existingBlock;

  const _TextBlockEditorSheet({
    required this.moduleId,
    required this.moduleService,
    this.existingBlock,
  });

  @override
  State<_TextBlockEditorSheet> createState() => _TextBlockEditorSheetState();
}

class _TextBlockEditorSheetState extends State<_TextBlockEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _markdownController;
  _EditorTab _tab = _EditorTab.write;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _markdownController = TextEditingController(
      text: widget.existingBlock?.textContent?.markdown ?? '',
    );
  }

  @override
  void dispose() {
    _markdownController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_isSaving) return;
    if (_tab == _EditorTab.preview && _markdownController.text.trim().isEmpty) {
      setState(() => _tab = _EditorTab.write);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _formKey.currentState?.validate();
      });
      return;
    }

    if (_tab == _EditorTab.write &&
        !(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    setState(() => _isSaving = true);
    final markdown = _markdownController.text;

    try {
      if (widget.existingBlock == null) {
        await widget.moduleService.createTextBlock(widget.moduleId, markdown);
      } else {
        await widget.moduleService.updateBlockContent(
          widget.existingBlock!.id,
          {'markdown': markdown},
        );
      }

      if (!mounted) return;
      Navigator.pop(context, true);
    } on ModuleServiceException catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final isEditing = widget.existingBlock != null;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomInset + 20),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isEditing ? 'Editar bloque de texto' : 'Nuevo bloque de texto',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 12),
              SegmentedButton<_EditorTab>(
                segments: const [
                  ButtonSegment<_EditorTab>(
                    value: _EditorTab.write,
                    icon: Icon(Icons.edit_outlined),
                    label: Text('Escribir'),
                  ),
                  ButtonSegment<_EditorTab>(
                    value: _EditorTab.preview,
                    icon: Icon(Icons.visibility_outlined),
                    label: Text('Vista previa'),
                  ),
                ],
                selected: {_tab},
                onSelectionChanged: _isSaving
                    ? null
                    : (selection) => setState(() => _tab = selection.first),
              ),
              const SizedBox(height: 16),
              if (_tab == _EditorTab.write)
                TextFormField(
                  controller: _markdownController,
                  enabled: !_isSaving,
                  maxLines: null,
                  minLines: 6,
                  keyboardType: TextInputType.multiline,
                  decoration: const InputDecoration(
                    labelText: 'Contenido Markdown',
                    hintText: '# Título\n\nEscribe el contenido aquí...',
                    alignLabelWithHint: true,
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'El contenido Markdown no puede estar vacío';
                    }
                    return null;
                  },
                )
              else
                Container(
                  constraints: const BoxConstraints(minHeight: 160),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                  child: _markdownController.text.trim().isEmpty
                      ? Text(
                          'Nada que previsualizar aún.',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                        )
                      : TextBlockWidget(markdown: _markdownController.text),
                ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _isSaving ? null : _save,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : const Text('Guardar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
