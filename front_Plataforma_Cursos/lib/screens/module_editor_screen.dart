import 'package:material_ui/material_ui.dart';
import '../core/locale_controller.dart';
import '../models/block_type.dart';
import '../models/card_block_content.dart';
import '../models/content_block.dart';
import '../models/course_module.dart';
import '../services/module_service.dart';
import '../widgets/blocks/block_renderer_widget.dart';
import '../widgets/blocks/card_block_widget.dart';
import '../widgets/blocks/text_block_widget.dart';
import '../widgets/editors/interactive_block_editors.dart';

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
    LocaleController.instance.locale.addListener(_onLocaleChanged);
    _loadModule();
  }

  @override
  void dispose() {
    LocaleController.instance.locale.removeListener(_onLocaleChanged);
    super.dispose();
  }

  void _onLocaleChanged() {
    if (mounted) setState(() {});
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
        translate: false,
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
      final updated = await widget.moduleService.publishModule(
        widget.moduleId,
        translate: false,
      );
      if (!mounted) return;
      setState(() {
        _module = updated;
        _isPublishing = false;
      });
      _showSnackBar(LocaleController.instance.strings.t('Módulo publicado correctamente.'));
    } on ModuleServiceException catch (e) {
      if (!mounted) return;
      setState(() => _isPublishing = false);
      _showSnackBar(e.message, isError: true);
    }
  }

  Future<void> _openAddBlockSelector() async {
    final selectedType = await showModalBottomSheet<BlockType>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) {
        final bottomInset = MediaQuery.of(context).viewInsets.bottom;
        final strings = LocaleController.instance.strings;
        return SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(16, 0, 16, bottomInset + 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  strings.t('Seleccionar tipo de bloque'),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 12),
                ...BlockType.values.map((type) {
                  final isEnabled = type != BlockType.build;

                  final String titleText;
                  final IconData iconData;
                  switch (type) {
                    case BlockType.text:
                      titleText = strings.t('Texto (Markdown)');
                      iconData = Icons.notes_rounded;
                      break;
                    case BlockType.card:
                      titleText = strings.t('Tarjeta (LaTeX / Código / Imagen)');
                      iconData = Icons.style_outlined;
                      break;
                    case BlockType.multipleChoice:
                      titleText = strings.t('Opción Múltiple');
                      iconData = Icons.checklist_rounded;
                      break;
                    case BlockType.trueFalse:
                      titleText = strings.t('Verdadero / Falso');
                      iconData = Icons.rule_rounded;
                      break;
                    case BlockType.matching:
                      titleText = strings.t('Ligar Pares');
                      iconData = Icons.compare_arrows_rounded;
                      break;
                    case BlockType.video:
                      titleText = strings.t('Video (YouTube)');
                      iconData = Icons.play_circle_outline;
                      break;
                    case BlockType.build:
                      titleText = type.displayLabel;
                      iconData = Icons.extension_outlined;
                      break;
                  }

                  return ListTile(
                    leading: Icon(iconData),
                    title: Text(titleText),
                    trailing: isEnabled
                        ? const Icon(Icons.chevron_right)
                        : Chip(label: Text(strings.t('Próximamente'))),
                    enabled: isEnabled,
                    onTap: isEnabled ? () => Navigator.pop(context, type) : null,
                  );
                }),
              ],
            ),
          ),
        );
      },
    );

    if (!mounted || selectedType == null) return;
    await _openEditorForType(selectedType);
  }

  Future<void> _openBlockEditor(ContentBlock block) async {
    await _openEditorForType(block.type, existingBlock: block);
  }

  Future<void> _openEditorForType(
    BlockType type, {
    ContentBlock? existingBlock,
  }) async {
    Widget? sheet;
    switch (type) {
      case BlockType.text:
        sheet = _TextBlockEditorSheet(
          moduleId: widget.moduleId,
          moduleService: widget.moduleService,
          existingBlock: existingBlock,
        );
        break;
      case BlockType.card:
        sheet = _CardBlockEditorSheet(
          moduleId: widget.moduleId,
          moduleService: widget.moduleService,
          existingBlock: existingBlock,
        );
        break;
      case BlockType.multipleChoice:
        sheet = MultipleChoiceBlockEditorSheet(
          moduleId: widget.moduleId,
          moduleService: widget.moduleService,
          existingBlock: existingBlock,
        );
        break;
      case BlockType.trueFalse:
        sheet = TrueFalseBlockEditorSheet(
          moduleId: widget.moduleId,
          moduleService: widget.moduleService,
          existingBlock: existingBlock,
        );
        break;
      case BlockType.matching:
        sheet = MatchingBlockEditorSheet(
          moduleId: widget.moduleId,
          moduleService: widget.moduleService,
          existingBlock: existingBlock,
        );
        break;
      case BlockType.video:
        sheet = VideoBlockEditorSheet(
          moduleId: widget.moduleId,
          moduleService: widget.moduleService,
          existingBlock: existingBlock,
        );
        break;
      case BlockType.build:
        return;
    }

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => sheet!,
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
    final strings = LocaleController.instance.strings;

    return Scaffold(
      appBar: AppBar(
        title: Text(_module != null
            ? '${strings.t('Editar:')} ${_module!.title}'
            : strings.t('Edición Módulo')),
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
              label: Text(strings.t('Publicar módulo')),
            ),
          ),
        ],
      ),
      floatingActionButton: (_isLoading || _module == null)
          ? null
          : FloatingActionButton.extended(
              onPressed: _openAddBlockSelector,
              icon: const Icon(Icons.add),
              label: Text(strings.t('Agregar bloque')),
            ),
      body: _buildBody(theme),
    );
  }

  Widget _buildBody(ThemeData theme) {
    final strings = LocaleController.instance.strings;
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
              Text(strings.t(_errorMessage!), textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _loadModule,
                child: Text(strings.t('Reintentar')),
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
            strings.t('Este módulo no tiene bloques aún.\nPulsa "+ Agregar bloque" para crear el primero.'),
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
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              '#${block.orderIndex + 1}',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Chip(
                              label: Text(block.type.displayLabel),
                              visualDensity: VisualDensity.compact,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                            ),
                            _StatusChip(isPublished: block.isPublished),
                          ],
                        ),
                      ),
                      if (block.type != BlockType.build)
                        IconButton(
                          tooltip: strings.t('Editar bloque'),
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints(
                            minWidth: 36,
                            minHeight: 36,
                          ),
                          onPressed: () => _openBlockEditor(block),
                          icon: const Icon(Icons.edit),
                        ),
                      IconButton(
                        tooltip: strings.t('Eliminar bloque'),
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints(
                          minWidth: 36,
                          minHeight: 36,
                        ),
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
    final strings = LocaleController.instance.strings;
    final backgroundColor = isPublished
        ? Colors.green.withValues(alpha: 0.15)
        : Colors.amber.withValues(alpha: 0.2);
    final foregroundColor =
        isPublished ? Colors.green.shade800 : Colors.amber.shade900;

    return Chip(
      label: Text(
        strings.t(isPublished ? 'Publicado' : 'Borrador'),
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
    final strings = LocaleController.instance.strings;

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
                strings.t(isEditing ? 'Editar bloque de texto' : 'Nuevo bloque de texto'),
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 12),
              SegmentedButton<_EditorTab>(
                segments: [
                  ButtonSegment<_EditorTab>(
                    value: _EditorTab.write,
                    icon: Icon(Icons.edit_outlined),
                    label: Text(strings.t('Escribir')),
                  ),
                  ButtonSegment<_EditorTab>(
                    value: _EditorTab.preview,
                    icon: Icon(Icons.visibility_outlined),
                    label: Text(strings.t('Vista previa')),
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
                  decoration: InputDecoration(
                    labelText: strings.t('Contenido Markdown'),
                    hintText: '# Título\n\nEscribe el contenido aquí...',
                    alignLabelWithHint: true,
                    border: const OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return strings.t('El contenido Markdown no puede estar vacío');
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
                          strings.t('Nada que previsualizar aún.'),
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
                    : Text(strings.t('Guardar')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CardBlockEditorSheet extends StatefulWidget {
  final String moduleId;
  final ModuleService moduleService;
  final ContentBlock? existingBlock;

  const _CardBlockEditorSheet({
    required this.moduleId,
    required this.moduleService,
    this.existingBlock,
  });

  @override
  State<_CardBlockEditorSheet> createState() => _CardBlockEditorSheetState();
}

class _CardBlockEditorSheetState extends State<_CardBlockEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _tagController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _valueController;
  late final TextEditingController _languageController;

  late CardResourceKind _resourceKind;
  _EditorTab _tab = _EditorTab.write;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final existingCard = widget.existingBlock?.cardContent;
    _titleController = TextEditingController(text: existingCard?.title ?? '');
    _tagController = TextEditingController(text: existingCard?.tag ?? '');
    _descriptionController =
        TextEditingController(text: existingCard?.description ?? '');
    _valueController =
        TextEditingController(text: existingCard?.resource.value ?? '');
    _languageController =
        TextEditingController(text: existingCard?.resource.language ?? '');
    _resourceKind = existingCard?.resource.kind ?? CardResourceKind.latex;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _tagController.dispose();
    _descriptionController.dispose();
    _valueController.dispose();
    _languageController.dispose();
    super.dispose();
  }

  CardBlockContent _buildCardContent() {
    final trimmedLang = _languageController.text.trim();
    return CardBlockContent(
      title: _titleController.text.trim(),
      tag: _tagController.text.trim(),
      description: _descriptionController.text.trim(),
      resource: CardResource(
        kind: _resourceKind,
        value: _valueController.text,
        language: _resourceKind == CardResourceKind.code &&
                trimmedLang.isNotEmpty
            ? trimmedLang
            : null,
      ),
    );
  }

  Future<void> _save() async {
    if (_isSaving) return;

    if (_tab == _EditorTab.preview) {
      if (_titleController.text.trim().isEmpty ||
          _valueController.text.trim().isEmpty) {
        setState(() => _tab = _EditorTab.write);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _formKey.currentState?.validate();
        });
        return;
      }
    } else if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    setState(() => _isSaving = true);
    final card = _buildCardContent();

    try {
      if (widget.existingBlock == null) {
        await widget.moduleService.createCardBlock(widget.moduleId, card);
      } else {
        await widget.moduleService.updateBlockContent(
          widget.existingBlock!.id,
          card.toJson(),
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

  String get _valueHint {
    switch (_resourceKind) {
      case CardResourceKind.latex:
        return r'\forall x \in \mathbb{R}, x^2 \ge 0';
      case CardResourceKind.code:
        return 'def suma(a, b):\n    return a + b';
      case CardResourceKind.image:
        return 'https://ejemplo.com/imagen.png';
      case CardResourceKind.text:
        return LocaleController.instance.strings.t('Texto corto o símbolo literal');
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final isEditing = widget.existingBlock != null;
    final strings = LocaleController.instance.strings;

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
                strings.t(isEditing ? 'Editar tarjeta' : 'Nueva tarjeta'),
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 12),
              SegmentedButton<_EditorTab>(
                segments: [
                  ButtonSegment<_EditorTab>(
                    value: _EditorTab.write,
                    icon: Icon(Icons.edit_outlined),
                    label: Text(strings.t('Escribir')),
                  ),
                  ButtonSegment<_EditorTab>(
                    value: _EditorTab.preview,
                    icon: Icon(Icons.visibility_outlined),
                    label: Text(strings.t('Vista previa')),
                  ),
                ],
                selected: {_tab},
                onSelectionChanged: _isSaving
                    ? null
                    : (selection) => setState(() => _tab = selection.first),
              ),
              const SizedBox(height: 16),
              if (_tab == _EditorTab.write) ...[
                TextFormField(
                  controller: _titleController,
                  enabled: !_isSaving,
                  decoration: InputDecoration(
                    labelText: strings.t('Título *'),
                    hintText: strings.t('Ej. Cuantificador universal'),
                    border: const OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return strings.t('El título es obligatorio');
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _tagController,
                  enabled: !_isSaving,
                  decoration: InputDecoration(
                    labelText: strings.t('Etiqueta (opcional)'),
                    hintText: 'Ej. #definicion',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<CardResourceKind>(
                  initialValue: _resourceKind,
                  decoration: InputDecoration(
                    labelText: strings.t('Tipo de recurso *'),
                    border: const OutlineInputBorder(),
                  ),
                  items: CardResourceKind.values
                      .map(
                        (kind) => DropdownMenuItem<CardResourceKind>(
                          value: kind,
                          child: Text(kind.displayLabel),
                        ),
                      )
                      .toList(),
                  onChanged: _isSaving
                      ? null
                      : (value) {
                          if (value != null) {
                            setState(() => _resourceKind = value);
                          }
                        },
                ),
                if (_resourceKind == CardResourceKind.code) ...[
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _languageController,
                    enabled: !_isSaving,
                    decoration: InputDecoration(
                      labelText: strings.t('Lenguaje (opcional)'),
                      hintText: 'Ej. python, lean, dart',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                TextFormField(
                  controller: _valueController,
                  enabled: !_isSaving,
                  maxLines: _resourceKind == CardResourceKind.image ? 2 : 4,
                  minLines: _resourceKind == CardResourceKind.image ? 1 : 2,
                  decoration: InputDecoration(
                    labelText: '${strings.t('Contenido del recurso')} (${_resourceKind.displayLabel}) *',
                    hintText: _valueHint,
                    alignLabelWithHint: true,
                    border: const OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return strings.t('El contenido del recurso es obligatorio');
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _descriptionController,
                  enabled: !_isSaving,
                  maxLines: 3,
                  minLines: 2,
                  decoration: InputDecoration(
                    labelText: strings.t('Descripción (opcional)'),
                    hintText: strings.t('Explica el concepto o fórmula brevemente'),
                    alignLabelWithHint: true,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ] else
                CardBlockWidget(card: _buildCardContent()),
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
                    : Text(strings.t('Guardar')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
