import 'package:material_ui/material_ui.dart';
import '../../core/locale_controller.dart';
import '../../models/block_type.dart';
import '../../models/card_block_content.dart';
import '../../models/content_block.dart';
import '../../models/matching_block_content.dart';
import '../../models/multiple_choice_block_content.dart';
import '../../models/true_false_block_content.dart';
import '../../models/video_block_content.dart';
import '../../services/module_service.dart';
import '../blocks/matching_block_widget.dart';
import '../blocks/multiple_choice_block_widget.dart';
import '../blocks/true_false_block_widget.dart';
import '../blocks/video_block_widget.dart';

enum _SheetTab { write, preview }

Widget _buildTabSelector({
  required _SheetTab selected,
  required bool isSaving,
  required ValueChanged<_SheetTab> onChanged,
}) {
  final strings = LocaleController.instance.strings;
  return SegmentedButton<_SheetTab>(
    segments: [
      ButtonSegment<_SheetTab>(
        value: _SheetTab.write,
        icon: Icon(Icons.edit_outlined),
        label: Text(strings.t('Escribir')),
      ),
      ButtonSegment<_SheetTab>(
        value: _SheetTab.preview,
        icon: Icon(Icons.visibility_outlined),
        label: Text(strings.t('Vista previa')),
      ),
    ],
    selected: {selected},
    onSelectionChanged: isSaving ? null : (s) => onChanged(s.first),
  );
}

Widget _buildSaveButton({
  required bool isSaving,
  required VoidCallback onPressed,
}) {
  final strings = LocaleController.instance.strings;
  return FilledButton(
    onPressed: isSaving ? null : onPressed,
    style: FilledButton.styleFrom(
      padding: const EdgeInsets.symmetric(vertical: 16),
    ),
    child: isSaving
        ? const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          )
        : Text(strings.t('Guardar')),
  );
}

void _showSheetError(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Theme.of(context).colorScheme.error,
        behavior: SnackBarBehavior.floating,
      ),
    );
}

// ============================================================================
// 1. MULTIPLE_CHOICE EDITOR
// ============================================================================

class _OptionEntry {
  final String id;
  final TextEditingController controller;
  bool isCorrect;

  _OptionEntry({
    required this.id,
    String initialText = '',
    this.isCorrect = false,
  }) : controller = TextEditingController(text: initialText);

  void dispose() => controller.dispose();
}

class MultipleChoiceBlockEditorSheet extends StatefulWidget {
  final String moduleId;
  final ModuleService moduleService;
  final ContentBlock? existingBlock;

  const MultipleChoiceBlockEditorSheet({
    super.key,
    required this.moduleId,
    required this.moduleService,
    this.existingBlock,
  });

  @override
  State<MultipleChoiceBlockEditorSheet> createState() =>
      _MultipleChoiceBlockEditorSheetState();
}

class _MultipleChoiceBlockEditorSheetState
    extends State<MultipleChoiceBlockEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _questionController;
  late final TextEditingController _explanationController;
  final List<_OptionEntry> _options = [];
  _SheetTab _tab = _SheetTab.write;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingBlock?.multipleChoiceContent;
    _questionController =
        TextEditingController(text: existing?.question ?? '');
    _explanationController =
        TextEditingController(text: existing?.explanation ?? '');

    if (existing != null && existing.options.length >= 2) {
      for (final opt in existing.options) {
        _options.add(
          _OptionEntry(
            id: opt.id,
            initialText: opt.text,
            isCorrect: opt.isCorrect,
          ),
        );
      }
    } else {
      _options.addAll([
        _OptionEntry(id: 'opt-1', isCorrect: true),
        _OptionEntry(id: 'opt-2', isCorrect: false),
      ]);
    }
  }

  @override
  void dispose() {
    _questionController.dispose();
    _explanationController.dispose();
    for (final opt in _options) {
      opt.dispose();
    }
    super.dispose();
  }

  void _addOption() {
    setState(() {
      _options.add(
        _OptionEntry(id: 'opt-${DateTime.now().microsecondsSinceEpoch}'),
      );
    });
  }

  void _removeOption(int index) {
    if (_options.length <= 2) return;
    setState(() {
      final removed = _options.removeAt(index);
      removed.dispose();
    });
  }

  MultipleChoiceBlockContent _buildContent() {
    return MultipleChoiceBlockContent(
      question: _questionController.text.trim(),
      options: _options
          .map(
            (o) => MultipleChoiceOption(
              id: o.id,
              text: o.controller.text.trim(),
              isCorrect: o.isCorrect,
            ),
          )
          .toList(),
      explanation: _explanationController.text.trim(),
    );
  }

  Future<void> _save() async {
    if (_isSaving) return;
    if (_tab == _SheetTab.preview) {
      setState(() => _tab = _SheetTab.write);
      WidgetsBinding.instance.addPostFrameCallback((_) => _save());
      return;
    }

    if (!(_formKey.currentState?.validate() ?? false)) return;

    if (!_options.any((o) => o.isCorrect)) {
      _showSheetError(
        context,
        LocaleController.instance.strings.t('Marca al menos una opción como correcta.'),
      );
      return;
    }

    setState(() => _isSaving = true);
    final content = _buildContent().toJson();

    try {
      if (widget.existingBlock == null) {
        await widget.moduleService.createBlock(
          widget.moduleId,
          BlockType.multipleChoice,
          content,
        );
      } else {
        await widget.moduleService.updateBlockContent(
          widget.existingBlock!.id,
          content,
        );
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } on ModuleServiceException catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      _showSheetError(context, e.message);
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
                strings.t(isEditing ? 'Editar opción múltiple' : 'Nueva opción múltiple'),
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 12),
              _buildTabSelector(
                selected: _tab,
                isSaving: _isSaving,
                onChanged: (t) => setState(() => _tab = t),
              ),
              const SizedBox(height: 16),
              if (_tab == _SheetTab.write) ...[
                TextFormField(
                  controller: _questionController,
                  enabled: !_isSaving,
                  maxLines: 3,
                  minLines: 2,
                  decoration: InputDecoration(
                    labelText: strings.t('Pregunta *'),
                    border: const OutlineInputBorder(),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? strings.t('La pregunta es obligatoria')
                      : null,
                ),
                const SizedBox(height: 14),
                Text(
                  strings.t('Opciones (marca las correctas):'),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                ...List.generate(_options.length, (i) {
                  final entry = _options[i];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Checkbox(
                          value: entry.isCorrect,
                          onChanged: _isSaving
                              ? null
                              : (val) => setState(
                                    () => entry.isCorrect = val == true,
                                  ),
                        ),
                        Expanded(
                          child: TextFormField(
                            controller: entry.controller,
                            enabled: !_isSaving,
                            decoration: InputDecoration(
                              labelText: '${strings.t('Opción')} ${i + 1} *',
                              border: const OutlineInputBorder(),
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? strings.t('Requerida')
                                : null,
                          ),
                        ),
                        if (_options.length > 2)
                          IconButton(
                            tooltip: strings.t('Eliminar opción'),
                            onPressed:
                                _isSaving ? null : () => _removeOption(i),
                            icon: const Icon(Icons.delete_outline),
                          ),
                      ],
                    ),
                  );
                }),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _isSaving ? null : _addOption,
                    icon: const Icon(Icons.add),
                    label: Text(strings.t('Agregar opción')),
                  ),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _explanationController,
                  enabled: !_isSaving,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: strings.t('Explicación (opcional)'),
                    border: const OutlineInputBorder(),
                  ),
                ),
              ] else
                MultipleChoiceBlockWidget(content: _buildContent()),
              const SizedBox(height: 16),
              _buildSaveButton(isSaving: _isSaving, onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// 2. TRUE_FALSE EDITOR
// ============================================================================

class TrueFalseBlockEditorSheet extends StatefulWidget {
  final String moduleId;
  final ModuleService moduleService;
  final ContentBlock? existingBlock;

  const TrueFalseBlockEditorSheet({
    super.key,
    required this.moduleId,
    required this.moduleService,
    this.existingBlock,
  });

  @override
  State<TrueFalseBlockEditorSheet> createState() =>
      _TrueFalseBlockEditorSheetState();
}

class _TrueFalseBlockEditorSheetState extends State<TrueFalseBlockEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _questionController;
  late final TextEditingController _explanationController;
  late bool _correctAnswer;
  _SheetTab _tab = _SheetTab.write;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingBlock?.trueFalseContent;
    _questionController =
        TextEditingController(text: existing?.question ?? '');
    _explanationController =
        TextEditingController(text: existing?.explanation ?? '');
    _correctAnswer = existing?.correctAnswer ?? true;
  }

  @override
  void dispose() {
    _questionController.dispose();
    _explanationController.dispose();
    super.dispose();
  }

  TrueFalseBlockContent _buildContent() {
    return TrueFalseBlockContent(
      question: _questionController.text.trim(),
      correctAnswer: _correctAnswer,
      explanation: _explanationController.text.trim(),
    );
  }

  Future<void> _save() async {
    if (_isSaving) return;
    if (_tab == _SheetTab.preview) {
      setState(() => _tab = _SheetTab.write);
      WidgetsBinding.instance.addPostFrameCallback((_) => _save());
      return;
    }

    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isSaving = true);
    final content = _buildContent().toJson();

    try {
      if (widget.existingBlock == null) {
        await widget.moduleService.createBlock(
          widget.moduleId,
          BlockType.trueFalse,
          content,
        );
      } else {
        await widget.moduleService.updateBlockContent(
          widget.existingBlock!.id,
          content,
        );
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } on ModuleServiceException catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      _showSheetError(context, e.message);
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
                strings.t(isEditing ? 'Editar Verdadero / Falso' : 'Nuevo Verdadero / Falso'),
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 12),
              _buildTabSelector(
                selected: _tab,
                isSaving: _isSaving,
                onChanged: (t) => setState(() => _tab = t),
              ),
              const SizedBox(height: 16),
              if (_tab == _SheetTab.write) ...[
                TextFormField(
                  controller: _questionController,
                  enabled: !_isSaving,
                  maxLines: 3,
                  minLines: 2,
                  decoration: InputDecoration(
                    labelText: strings.t('Afirmación *'),
                    border: const OutlineInputBorder(),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? strings.t('La afirmación es obligatoria')
                      : null,
                ),
                const SizedBox(height: 14),
                Text(
                  strings.t('Respuesta correcta:'),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                SegmentedButton<bool>(
                  segments: [
                    ButtonSegment<bool>(
                      value: true,
                      icon: Icon(Icons.check_circle_outline),
                      label: Text(strings.t('Verdadero')),
                    ),
                    ButtonSegment<bool>(
                      value: false,
                      icon: Icon(Icons.highlight_off),
                      label: Text(strings.t('Falso')),
                    ),
                  ],
                  selected: {_correctAnswer},
                  onSelectionChanged: _isSaving
                      ? null
                      : (s) => setState(() => _correctAnswer = s.first),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _explanationController,
                  enabled: !_isSaving,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: strings.t('Explicación (opcional)'),
                    border: const OutlineInputBorder(),
                  ),
                ),
              ] else
                TrueFalseBlockWidget(content: _buildContent()),
              const SizedBox(height: 16),
              _buildSaveButton(isSaving: _isSaving, onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// 3. MATCHING EDITOR
// ============================================================================

class _PairEntry {
  final String id;
  CardResourceKind leftKind;
  final TextEditingController leftController;
  final TextEditingController rightController;

  _PairEntry({
    required this.id,
    this.leftKind = CardResourceKind.latex,
    String initialLeft = '',
    String initialRight = '',
  }) : leftController = TextEditingController(text: initialLeft),
       rightController = TextEditingController(text: initialRight);

  void dispose() {
    leftController.dispose();
    rightController.dispose();
  }
}

class MatchingBlockEditorSheet extends StatefulWidget {
  final String moduleId;
  final ModuleService moduleService;
  final ContentBlock? existingBlock;

  const MatchingBlockEditorSheet({
    super.key,
    required this.moduleId,
    required this.moduleService,
    this.existingBlock,
  });

  @override
  State<MatchingBlockEditorSheet> createState() =>
      _MatchingBlockEditorSheetState();
}

class _MatchingBlockEditorSheetState extends State<MatchingBlockEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _instructionController;
  final List<_PairEntry> _pairs = [];
  _SheetTab _tab = _SheetTab.write;
  bool _isSaving = false;
  bool _isLoadingCards = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingBlock?.matchingContent;
    _instructionController = TextEditingController(
      text: existing?.instruction ?? 'Relaciona los pares correspondientes',
    );

    if (existing != null && existing.pairs.length >= 2) {
      for (final p in existing.pairs) {
        _pairs.add(
          _PairEntry(
            id: p.id,
            leftKind: p.left.kind == CardResourceKind.latex
                ? CardResourceKind.latex
                : CardResourceKind.text,
            initialLeft: p.left.value,
            initialRight: p.right,
          ),
        );
      }
    } else {
      _pairs.addAll([
        _PairEntry(id: 'pair-1'),
        _PairEntry(id: 'pair-2'),
      ]);
    }
  }

  @override
  void dispose() {
    _instructionController.dispose();
    for (final p in _pairs) {
      p.dispose();
    }
    super.dispose();
  }

  void _addPair() {
    setState(() {
      _pairs.add(
        _PairEntry(id: 'pair-${DateTime.now().microsecondsSinceEpoch}'),
      );
    });
  }

  void _removePair(int index) {
    if (_pairs.length <= 2) return;
    setState(() {
      final removed = _pairs.removeAt(index);
      removed.dispose();
    });
  }

  Future<void> _importFromCard(_PairEntry entry) async {
    if (_isLoadingCards) return;
    setState(() => _isLoadingCards = true);

    try {
      final cards = await widget.moduleService.getCourseCards(widget.moduleId);
      if (!mounted) return;
      setState(() => _isLoadingCards = false);

      if (cards.isEmpty) {
        _showSheetError(
          context,
          LocaleController.instance.strings.t('No hay tarjetas CARD disponibles en este curso todavía.'),
        );
        return;
      }

      final selected = await showDialog<CardBlockContent>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(LocaleController.instance.strings.t('Importar desde tarjeta')),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: cards.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final card = cards[index].cardContent;
                if (card == null) return const SizedBox.shrink();
                return ListTile(
                  title: Text(card.title),
                  subtitle: Text(
                    card.description.isNotEmpty
                        ? card.description
                        : card.resource.value,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Chip(label: Text(card.resource.kind.displayLabel)),
                  onTap: () => Navigator.pop(context, card),
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(LocaleController.instance.strings.t('Cancelar')),
            ),
          ],
        ),
      );

      if (selected != null && mounted) {
        setState(() {
          entry.leftKind = selected.resource.kind == CardResourceKind.latex
              ? CardResourceKind.latex
              : CardResourceKind.text;
          entry.leftController.text = selected.resource.value;
          entry.rightController.text = selected.description.isNotEmpty
              ? selected.description
              : selected.title;
        });
      }
    } on ModuleServiceException catch (e) {
      if (!mounted) return;
      setState(() => _isLoadingCards = false);
      _showSheetError(context, e.message);
    }
  }

  MatchingBlockContent _buildContent() {
    final instruction = _instructionController.text.trim();
    return MatchingBlockContent(
      instruction: instruction.isNotEmpty
          ? instruction
          : 'Relaciona los pares correspondientes',
      pairs: _pairs
          .map(
            (p) => MatchingPair(
              id: p.id,
              left: CardResource(
                kind: p.leftKind,
                value: p.leftController.text.trim(),
              ),
              right: p.rightController.text.trim(),
            ),
          )
          .toList(),
    );
  }

  Future<void> _save() async {
    if (_isSaving) return;
    if (_tab == _SheetTab.preview) {
      setState(() => _tab = _SheetTab.write);
      WidgetsBinding.instance.addPostFrameCallback((_) => _save());
      return;
    }

    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isSaving = true);
    final content = _buildContent().toJson();

    try {
      if (widget.existingBlock == null) {
        await widget.moduleService.createBlock(
          widget.moduleId,
          BlockType.matching,
          content,
        );
      } else {
        await widget.moduleService.updateBlockContent(
          widget.existingBlock!.id,
          content,
        );
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } on ModuleServiceException catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      _showSheetError(context, e.message);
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
                strings.t(isEditing ? 'Editar Ligar Pares' : 'Nuevo Ligar Pares'),
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 12),
              _buildTabSelector(
                selected: _tab,
                isSaving: _isSaving,
                onChanged: (t) => setState(() => _tab = t),
              ),
              const SizedBox(height: 16),
              if (_tab == _SheetTab.write) ...[
                TextFormField(
                  controller: _instructionController,
                  enabled: !_isSaving,
                  decoration: InputDecoration(
                    labelText: strings.t('Instrucción'),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),
                ...List.generate(_pairs.length, (i) {
                  final entry = _pairs[i];
                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                '${strings.t('Par')} #${i + 1}',
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              Wrap(
                                spacing: 4,
                                children: [
                                  TextButton.icon(
                                    onPressed: (_isSaving || _isLoadingCards)
                                        ? null
                                        : () => _importFromCard(entry),
                                    icon: const Icon(
                                      Icons.download_outlined,
                                      size: 18,
                                    ),
                                    label: Text(strings.t('Importar de tarjeta')),
                                  ),
                                  if (_pairs.length > 2)
                                    IconButton(
                                      tooltip: strings.t('Eliminar par'),
                                      onPressed: _isSaving
                                          ? null
                                          : () => _removePair(i),
                                      icon: const Icon(Icons.delete_outline),
                                    ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<CardResourceKind>(
                            initialValue: entry.leftKind,
                            decoration: InputDecoration(
                              labelText: strings.t('Tipo recurso izquierdo'),
                              border: const OutlineInputBorder(),
                            ),
                            items: [
                              DropdownMenuItem(
                                value: CardResourceKind.latex,
                                child: Text(strings.t('LaTeX')),
                              ),
                              DropdownMenuItem(
                                value: CardResourceKind.text,
                                child: Text(strings.t('Texto')),
                              ),
                            ],
                            onChanged: _isSaving
                                ? null
                                : (val) {
                                    if (val != null) {
                                      setState(() => entry.leftKind = val);
                                    }
                                  },
                          ),
                          const SizedBox(height: 10),
                          TextFormField(
                            controller: entry.leftController,
                            enabled: !_isSaving,
                            decoration: InputDecoration(
                              labelText: entry.leftKind == CardResourceKind.latex
                                  ? strings.t('Fórmula / Símbolo LaTeX *')
                                  : strings.t('Valor izquierdo *'),
                              border: const OutlineInputBorder(),
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? strings.t('Requerido')
                                : null,
                          ),
                          const SizedBox(height: 10),
                          TextFormField(
                            controller: entry.rightController,
                            enabled: !_isSaving,
                            decoration: InputDecoration(
                              labelText: strings.t('Descripción derecha *'),
                              border: const OutlineInputBorder(),
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? strings.t('Requerida')
                                : null,
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _isSaving ? null : _addPair,
                    icon: const Icon(Icons.add),
                    label: Text(strings.t('Agregar par')),
                  ),
                ),
              ] else
                MatchingBlockWidget(content: _buildContent()),
              const SizedBox(height: 16),
              _buildSaveButton(isSaving: _isSaving, onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// 4. VIDEO EDITOR
// ============================================================================

class VideoBlockEditorSheet extends StatefulWidget {
  final String moduleId;
  final ModuleService moduleService;
  final ContentBlock? existingBlock;

  const VideoBlockEditorSheet({
    super.key,
    required this.moduleId,
    required this.moduleService,
    this.existingBlock,
  });

  @override
  State<VideoBlockEditorSheet> createState() => _VideoBlockEditorSheetState();
}

class _VideoBlockEditorSheetState extends State<VideoBlockEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _urlController;
  late final TextEditingController _captionController;
  String? _extractedId;
  _SheetTab _tab = _SheetTab.write;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingBlock?.videoContent;
    _titleController = TextEditingController(text: existing?.title ?? '');
    _urlController = TextEditingController(text: existing?.url ?? '');
    _captionController = TextEditingController(text: existing?.caption ?? '');
    _extractedId = VideoBlockContent.extractYoutubeId(_urlController.text);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _urlController.dispose();
    _captionController.dispose();
    super.dispose();
  }

  VideoBlockContent _buildContent() {
    final url = _urlController.text.trim();
    return VideoBlockContent(
      title: _titleController.text.trim(),
      url: url,
      videoId: VideoBlockContent.extractYoutubeId(url) ?? '',
      caption: _captionController.text.trim(),
    );
  }

  Future<void> _save() async {
    if (_isSaving) return;
    if (_tab == _SheetTab.preview) {
      setState(() => _tab = _SheetTab.write);
      WidgetsBinding.instance.addPostFrameCallback((_) => _save());
      return;
    }

    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isSaving = true);
    final content = _buildContent().toJson();

    try {
      if (widget.existingBlock == null) {
        await widget.moduleService.createBlock(
          widget.moduleId,
          BlockType.video,
          content,
        );
      } else {
        await widget.moduleService.updateBlockContent(
          widget.existingBlock!.id,
          content,
        );
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } on ModuleServiceException catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      _showSheetError(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final isEditing = widget.existingBlock != null;
    final hasValidId = _extractedId != null;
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
                strings.t(isEditing ? 'Editar video (YouTube)' : 'Nuevo video (YouTube)'),
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 12),
              _buildTabSelector(
                selected: _tab,
                isSaving: _isSaving,
                onChanged: (t) => setState(() => _tab = t),
              ),
              const SizedBox(height: 16),
              if (_tab == _SheetTab.write) ...[
                TextFormField(
                  controller: _urlController,
                  enabled: !_isSaving,
                  keyboardType: TextInputType.url,
                  decoration: InputDecoration(
                    labelText: strings.t('URL de YouTube *'),
                    hintText: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
                    border: const OutlineInputBorder(),
                  ),
                  onChanged: (value) {
                    setState(() {
                      _extractedId = VideoBlockContent.extractYoutubeId(value);
                    });
                  },
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return strings.t('La URL de YouTube es obligatoria');
                    }
                    if (VideoBlockContent.extractYoutubeId(value) == null) {
                      return strings.t('URL inválida (usa youtube.com/watch?v=, youtu.be/ o shorts/)');
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 8),
                if (_urlController.text.trim().isNotEmpty)
                  Row(
                    children: [
                      Icon(
                        hasValidId ? Icons.check_circle : Icons.error_outline,
                        size: 18,
                        color: hasValidId
                            ? Colors.green.shade700
                            : Theme.of(context).colorScheme.error,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        hasValidId
                            ? '${strings.t('ID detectado:')} $_extractedId'
                            : strings.t('No se detectó un ID de YouTube válido (11 caracteres)'),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: hasValidId
                                  ? Colors.green.shade800
                                  : Theme.of(context).colorScheme.error,
                            ),
                      ),
                    ],
                  ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _titleController,
                  enabled: !_isSaving,
                  decoration: InputDecoration(
                    labelText: strings.t('Título (opcional)'),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _captionController,
                  enabled: !_isSaving,
                  decoration: InputDecoration(
                    labelText: strings.t('Descripción / Pie (opcional)'),
                    border: const OutlineInputBorder(),
                  ),
                ),
              ] else
                VideoBlockWidget(content: _buildContent()),
              const SizedBox(height: 16),
              _buildSaveButton(isSaving: _isSaving, onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }
}
