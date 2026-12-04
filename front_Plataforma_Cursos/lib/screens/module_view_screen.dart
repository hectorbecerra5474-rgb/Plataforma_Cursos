import 'package:material_ui/material_ui.dart';
import '../core/locale_controller.dart';
import '../models/block_type.dart';
import '../models/content_block.dart';
import '../models/course_module.dart';
import '../services/auth_service.dart';
import '../services/course_service.dart';
import '../services/module_service.dart';
import '../widgets/blocks/block_renderer_widget.dart';
import '../widgets/social_share_card_dialog.dart';
import 'module_editor_screen.dart';

class ModuleViewScreen extends StatefulWidget {
  final AuthUser user;
  final ModuleService moduleService;
  final CourseService? courseService;
  final String? moduleId;
  final bool isExam;
  final int passingScore;
  final bool canEdit;
  final VoidCallback onLogout;

  const ModuleViewScreen({
    super.key,
    required this.user,
    required this.moduleService,
    this.courseService,
    this.moduleId,
    this.isExam = false,
    this.passingScore = 100,
    this.canEdit = false,
    required this.onLogout,
  });

  @override
  State<ModuleViewScreen> createState() => _ModuleViewScreenState();
}

class _ModuleViewScreenState extends State<ModuleViewScreen> {
  CourseModule? _module;
  bool _isLoading = true;
  bool _isSubmitting = false;
  bool _examSubmitted = false;
  int _examAttempt = 0;
  final Map<String, bool?> _examResults = {};
  final Map<String, Set<String>> _mcSelections = {};
  final Map<String, bool?> _tfSelections = {};
  final Map<String, Map<String, String>> _matchingSelections = {};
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
    if (!mounted) return;
    setState(() {});
    _loadModule();
  }

  bool get _effectiveIsExam => _module?.isExam ?? widget.isExam;
  int get _effectivePassingScore =>
      _module?.passingScore ?? widget.passingScore;

  static bool _isEvaluableBlock(ContentBlock block) {
    return block.type == BlockType.multipleChoice ||
        block.type == BlockType.trueFalse ||
        block.type == BlockType.matching;
  }

  Future<void> _loadModule() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final module = widget.moduleId != null
          ? await widget.moduleService.getModuleById(
              widget.moduleId!,
              publishedOnly: true,
            )
          : await widget.moduleService.getDefaultModule(
              publishedOnly: true,
            );
      if (!mounted) return;
      setState(() {
        _module = module;
        _isLoading = false;
        _examSubmitted = false;
        _examResults.clear();
        _mcSelections.clear();
        _tfSelections.clear();
        _matchingSelections.clear();
        for (final block in module.blocks) {
          if (_isEvaluableBlock(block)) {
            _examResults[block.id] = null;
          }
        }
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
        _errorMessage = 'No se pudo cargar el módulo.';
        _isLoading = false;
      });
    }
  }

  Future<void> _openEditor() async {
    final module = _module;
    if (module == null || !widget.canEdit) return;

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ModuleEditorScreen(
          moduleId: module.id,
          moduleService: widget.moduleService,
        ),
      ),
    );

    if (!mounted) return;
    await _loadModule();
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

  Future<void> _showCelebrationDialog({
    required String title,
    required String subtitle,
    required String highlightText,
  }) async {
    final shouldContinue = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(
          Icons.emoji_events_rounded,
          size: 44,
          color: Colors.amber.shade700,
        ),
        title: Text(title),
        content: Text(subtitle),
        actions: [
          OutlinedButton.icon(
            onPressed: () {
              SocialShareCardDialog.show(
                dialogContext,
                badgeTitle: title,
                highlightText: highlightText,
                subtitle: subtitle,
                username: widget.user.username,
              );
            },
            icon: const Icon(Icons.share),
            label: const Text('Compartir logro'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Continuar al temario'),
          ),
        ],
      ),
    );

    if (shouldContinue == true && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _completeRegularModule() async {
    final module = _module;
    final courseService = widget.courseService;
    if (module == null || _isSubmitting) return;

    if (courseService == null) {
      Navigator.of(context).pop(true);
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final result = await courseService.completeModule(module.id, score: 100);
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      final passed = result['passed'] != false;
      if (passed) {
        final strings = LocaleController.instance.strings;
        await _showCelebrationDialog(
          title: strings.t('¡Módulo completado!'),
          highlightText: module.title,
          subtitle: strings.t('Has completado este módulo exitosamente.'),
        );
      } else {
        Navigator.of(context).pop(true);
      }
    } on CourseServiceException catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      _showSnackBar(e.message, isError: true);
    }
  }

  bool get _allExamQuestionsAnswered {
    if (_examResults.isEmpty) return true;
    return !_examResults.values.contains(null);
  }

  Future<void> _submitExam() async {
    final module = _module;
    if (module == null || _isSubmitting || !_allExamQuestionsAnswered) return;

    final total = _examResults.length;
    final correct = _examResults.values.where((v) => v == true).length;
    final score = total == 0 ? 100 : ((correct / total) * 100).round();
    final passingScore = _effectivePassingScore;

    setState(() {
      _examSubmitted = true;
      _isSubmitting = true;
    });

    try {
      bool passed = score >= passingScore;
      if (widget.courseService != null) {
        final result = await widget.courseService!.completeModule(
          module.id,
          score: score,
        );
        if (result['passed'] is bool) {
          passed = result['passed'] == true;
        }
      }
      if (!mounted) return;
      setState(() => _isSubmitting = false);

      if (passed) {
        final strings = LocaleController.instance.strings;
        await _showCelebrationDialog(
          title: '${strings.t('¡Examen aprobado con')} $score%!',
          highlightText: module.title,
          subtitle: '${strings.t('Superaste la nota mínima de')} $passingScore%.',
        );
      } else {
        final strings = LocaleController.instance.strings;
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (dialogContext) => AlertDialog(
            title: Text(strings.t('Examen no aprobado')),
            content: Text(
              '${strings.t('Obtuviste')} $score% (${strings.t('mínimo requerido')}: $passingScore%). ${strings.t('Debes repetir todo el examen.')}',
            ),
            actions: [
              FilledButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                  _resetExamAttempt();
                },
                child: Text(strings.t('Reintentar examen completo')),
              ),
            ],
          ),
        );
      }
    } on CourseServiceException catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      _showSnackBar(e.message, isError: true);
    }
  }

  void _resetExamAttempt() {
    setState(() {
      _examSubmitted = false;
      _examAttempt += 1;
      _mcSelections.clear();
      _tfSelections.clear();
      _matchingSelections.clear();
      for (final key in _examResults.keys.toList()) {
        _examResults[key] = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = LocaleController.instance.strings;

    return Scaffold(
      appBar: AppBar(
        title: Text(_module?.title ?? strings.t('Módulo')),
        actions: [
          if (_module != null && widget.canEdit)
            TextButton.icon(
              onPressed: _openEditor,
              icon: const Icon(Icons.edit_note),
              label: Text(strings.t('Editar módulo')),
            ),
          IconButton(
            tooltip: strings.t('Cerrar sesión'),
            onPressed: widget.onLogout,
            icon: const Icon(Icons.logout),
          ),
        ],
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
              Icon(
                Icons.cloud_off_rounded,
                size: 48,
                color: theme.colorScheme.error,
              ),
              const SizedBox(height: 12),
              Text(
                strings.t(_errorMessage!),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _loadModule,
                icon: const Icon(Icons.refresh),
                label: Text(strings.t('Reintentar')),
              ),
            ],
          ),
        ),
      );
    }

    final blocks = _module?.blocks ?? const [];

    if (blocks.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadModule,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 80),
            Icon(
              Icons.article_outlined,
              size: 56,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            Text(
              strings.t('Aún no hay bloques publicados en este módulo.'),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            if (widget.canEdit) ...[
              const SizedBox(height: 8),
              Text(
                strings.t('Usa "Editar módulo" para agregar y publicar contenido.'),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      );
    }

    final isExam = _effectiveIsExam;

    return RefreshIndicator(
      onRefresh: _loadModule,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final horizontalPadding = constraints.maxWidth > 840
              ? (constraints.maxWidth - 780) / 2
              : 16.0;
          final headerOffset = isExam ? 1 : 0;
          final hasFooter = isExam || widget.courseService != null;
          final itemCount =
              headerOffset + blocks.length + (hasFooter ? 1 : 0);

          return ListView.builder(
            key: ValueKey('attempt-$_examAttempt'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPadding,
              vertical: 20,
            ),
            itemCount: itemCount,
            itemBuilder: (context, index) {
              if (isExam && index == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.tertiaryContainer.withValues(
                        alpha: 0.6,
                      ),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: theme.colorScheme.tertiary.withValues(
                          alpha: 0.4,
                        ),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.quiz_outlined,
                          color: theme.colorScheme.onTertiaryContainer,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${strings.t('Modo Examen — Responde todas las preguntas en un solo intento. Nota mínima para aprobar: ')}$_effectivePassingScore%',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onTertiaryContainer,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }

              final blockIndex = index - headerOffset;
              if (blockIndex < blocks.length) {
                final block = blocks[blockIndex];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: BlockRendererWidget(
                    block: block,
                    examMode: isExam,
                    examSubmitted: _examSubmitted,
                    selectedOptionIds: _mcSelections[block.id],
                    selectedAnswer: _tfSelections[block.id],
                    matchedPairs: _matchingSelections[block.id],
                    isSubmitted: isExam ? _examSubmitted : null,
                    isLocked: isExam ? _examSubmitted : null,
                    onMultipleChoiceChanged: (ids) {
                      _mcSelections[block.id] = ids;
                    },
                    onTrueFalseChanged: (val) {
                      _tfSelections[block.id] = val;
                    },
                    onMatchingChanged: (pairs) {
                      _matchingSelections[block.id] = pairs;
                    },
                    onAnswerEvaluated: _isEvaluableBlock(block)
                        ? (result) {
                            setState(() {
                              _examResults[block.id] = result;
                            });
                          }
                        : null,
                  ),
                );
              }

              return Padding(
                padding: const EdgeInsets.only(top: 8),
                child: isExam
                    ? FilledButton.icon(
                        onPressed:
                            (_isSubmitting ||
                                _examSubmitted ||
                                !_allExamQuestionsAnswered)
                            ? null
                            : _submitExam,
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                        icon: _isSubmitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.assignment_turned_in_outlined),
                        label: Text(strings.t('Enviar y calificar examen')),
                      )
                    : FilledButton.icon(
                        onPressed:
                            _isSubmitting ? null : _completeRegularModule,
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                        icon: _isSubmitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.check_circle_outline),
                        label: Text(strings.t('Completar módulo y continuar')),
                      ),
              );
            },
          );
        },
      ),
    );
  }
}
