import 'package:flutter_stripe/flutter_stripe.dart' hide Card;
import 'package:material_ui/material_ui.dart';
import '../core/locale_controller.dart';
import '../models/course_detail.dart';
import '../models/course_module.dart';
import '../services/auth_service.dart';
import '../services/certificate_service.dart';
import '../services/course_service.dart';
import '../services/module_service.dart';
import '../services/payment_service.dart';
import 'certificate_screen.dart';
import 'module_editor_screen.dart';
import 'module_view_screen.dart';

class CourseSyllabusScreen extends StatefulWidget {
  final String courseId;
  final AuthUser user;
  final CourseService courseService;
  final ModuleService moduleService;
  final VoidCallback onLogout;

  const CourseSyllabusScreen({
    super.key,
    required this.courseId,
    required this.user,
    required this.courseService,
    required this.moduleService,
    required this.onLogout,
  });

  @override
  State<CourseSyllabusScreen> createState() => _CourseSyllabusScreenState();
}

class _CourseSyllabusScreenState extends State<CourseSyllabusScreen> {
  CourseDetail? _course;
  bool _isLoading = true;
  bool _isMutating = false;
  bool _isIssuingCertificate = false;
  bool _isPurchasing = false;
  bool _isEditorMode = false;
  String? _errorMessage;

  bool get _isAuthor {
    final course = _course;
    if (course == null) return false;
    return course.authorId == widget.user.id || widget.user.role == 'admin';
  }

  @override
  void initState() {
    super.initState();
    LocaleController.instance.locale.addListener(_onLocaleChanged);
    _loadSyllabus();
  }

  @override
  void dispose() {
    LocaleController.instance.locale.removeListener(_onLocaleChanged);
    super.dispose();
  }

  void _onLocaleChanged() {
    if (!mounted) return;
    setState(() {});
    _loadSyllabus();
  }

  Future<void> _loadSyllabus() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final course = await widget.courseService.getCourseDetail(widget.courseId);
      if (!mounted) return;
      setState(() {
        _course = course;
        _isLoading = false;
      });
    } on CourseServiceException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'No se pudo cargar el temario del curso.';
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

  bool _hasCourseAccess(CourseDetail course) {
    return course.price <= 0 ||
        course.isPurchased ||
        course.authorId == widget.user.id ||
        widget.user.role == 'admin';
  }

  bool _isUnlocked(CourseDetail course, List<CourseModule> modules, int index) {
    if (!_hasCourseAccess(course)) return false;
    if (index == 0) return true;
    return modules[index - 1].isCompleted;
  }

  Future<void> _purchaseCourse(CourseDetail course) async {
    if (_isPurchasing) return;
    setState(() => _isPurchasing = true);

    try {
      final paymentService = PaymentService(
        apiClient: widget.courseService.apiClient,
      );
      await paymentService.purchaseCourse(course.id);
      if (!mounted) return;
      setState(() => _isPurchasing = false);
      _showSnackBar('¡Compra completada! Módulos desbloqueados.');
      await _loadSyllabus();
    } on StripeException catch (e) {
      if (!mounted) return;
      setState(() => _isPurchasing = false);
      final msg = e.error.code == FailureCode.Canceled
          ? 'Pago cancelado por el usuario.'
          : (e.error.localizedMessage ?? 'No se pudo completar el pago.');
      _showSnackBar(msg, isError: e.error.code != FailureCode.Canceled);
    } on PaymentServiceException catch (e) {
      if (!mounted) return;
      setState(() => _isPurchasing = false);
      _showSnackBar(e.message, isError: true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isPurchasing = false);
      _showSnackBar('Ocurrió un error al procesar el pago.', isError: true);
    }
  }

  Future<void> _openModule(
    CourseDetail course,
    CourseModule item,
    bool unlocked,
  ) async {
    if (!_hasCourseAccess(course)) {
      _showSnackBar('Compra el curso para desbloquear este contenido');
      return;
    }
    if (!unlocked && !_isEditorMode) {
      _showSnackBar(
        'Completa el módulo o examen anterior para desbloquear este contenido',
      );
      return;
    }

    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ModuleViewScreen(
          user: widget.user,
          moduleService: widget.moduleService,
          courseService: widget.courseService,
          moduleId: item.id,
          isExam: item.isExam,
          passingScore: item.passingScore,
          canEdit: _isAuthor,
          onLogout: widget.onLogout,
        ),
      ),
    );

    if (mounted) {
      await _loadSyllabus();
    }
  }

  Future<void> _openEditor(CourseModule item) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ModuleEditorScreen(
          moduleId: item.id,
          moduleService: widget.moduleService,
        ),
      ),
    );
    if (mounted) {
      await _loadSyllabus();
    }
  }

  Future<void> _moveModule(
    List<CourseModule> modules,
    int index,
    int delta,
  ) async {
    final targetIndex = index + delta;
    if (_isMutating || targetIndex < 0 || targetIndex >= modules.length) {
      return;
    }

    final reordered = List<CourseModule>.from(modules);
    final moved = reordered.removeAt(index);
    reordered.insert(targetIndex, moved);

    setState(() => _isMutating = true);
    try {
      await widget.courseService.reorderModules(
        widget.courseId,
        reordered.map((m) => m.id).toList(),
      );
      if (!mounted) return;
      await _loadSyllabus();
    } on CourseServiceException catch (e) {
      _showSnackBar(e.message, isError: true);
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _confirmDeleteModule(CourseModule item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(item.isExam ? 'Eliminar examen' : 'Eliminar módulo'),
        content: Text(
          '¿Seguro que deseas eliminar "${item.title}" y todo su contenido?',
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

    setState(() => _isMutating = true);
    try {
      await widget.courseService.deleteModule(item.id);
      if (!mounted) return;
      await _loadSyllabus();
      _showSnackBar(
        item.isExam ? 'Examen eliminado.' : 'Módulo eliminado.',
      );
    } on CourseServiceException catch (e) {
      _showSnackBar(e.message, isError: true);
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _openCertificate() async {
    if (_isIssuingCertificate) return;
    setState(() => _isIssuingCertificate = true);

    try {
      final certService = CertificateService(
        apiClient: widget.courseService.apiClient,
      );
      final cert = await certService.issueOrGetCertificate(widget.courseId);
      if (!mounted) return;
      setState(() => _isIssuingCertificate = false);

      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => CertificateScreen(certificate: cert),
        ),
      );
    } on CertificateServiceException catch (e) {
      if (!mounted) return;
      setState(() => _isIssuingCertificate = false);
      _showSnackBar(e.message, isError: true);
    }
  }

  Future<void> _openAddMenu() async {
    final isExam = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.menu_book_outlined),
              title: const Text('Nuevo Módulo'),
              subtitle: const Text('Lección con bloques de texto, tarjetas o práctica'),
              onTap: () => Navigator.pop(context, false),
            ),
            ListTile(
              leading: const Icon(Icons.quiz_outlined),
              title: const Text('Nuevo Examen'),
              subtitle: const Text('Evaluación estricta con nota mínima de aprobación'),
              onTap: () => Navigator.pop(context, true),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );

    if (isExam == null || !mounted) return;
    await _showCreateModuleDialog(isExam: isExam);
  }

  Future<void> _showCreateModuleDialog({required bool isExam}) async {
    final formKey = GlobalKey<FormState>();
    final titleController = TextEditingController();
    int passingScore = 80;
    bool isCreating = false;

    final createdModule = await showDialog<CourseModule>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final strings = LocaleController.instance.strings;
            return AlertDialog(
              title: Text(strings.t(isExam ? 'Nuevo Examen' : 'Nuevo Módulo')),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        controller: titleController,
                        enabled: !isCreating,
                        decoration: InputDecoration(
                          labelText: strings.t(isExam ? 'Título del examen *' : 'Título del módulo *'),
                          hintText: strings.t(isExam ? 'Ej. Evaluación Parcial 1' : 'Ej. Módulo 2: Cuantificadores'),
                          border: const OutlineInputBorder(),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? strings.t('El título es obligatorio')
                            : null,
                      ),
                      if (isExam) ...[
                        const SizedBox(height: 14),
                        DropdownButtonFormField<int>(
                          initialValue: passingScore,
                          decoration: InputDecoration(
                            labelText: strings.t('Nota mínima de aprobación'),
                            border: const OutlineInputBorder(),
                          ),
                          items: const [
                            DropdownMenuItem(value: 60, child: Text('60%')),
                            DropdownMenuItem(value: 70, child: Text('70%')),
                            DropdownMenuItem(value: 80, child: Text('80%')),
                            DropdownMenuItem(value: 90, child: Text('90%')),
                            DropdownMenuItem(value: 100, child: Text('100%')),
                          ],
                          onChanged: isCreating
                              ? null
                              : (val) {
                                  if (val != null) {
                                    setDialogState(() => passingScore = val);
                                  }
                                },
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed:
                      isCreating ? null : () => Navigator.pop(dialogContext),
                  child: Text(strings.t('Cancelar')),
                ),
                FilledButton(
                  onPressed: isCreating
                      ? null
                      : () async {
                          if (!(formKey.currentState?.validate() ?? false)) {
                            return;
                          }
                          setDialogState(() => isCreating = true);
                          try {
                            final created =
                                await widget.courseService.createModule(
                              courseId: widget.courseId,
                              title: titleController.text.trim(),
                              isExam: isExam,
                              passingScore: isExam ? passingScore : 100,
                            );
                            if (dialogContext.mounted) {
                              Navigator.pop(dialogContext, created);
                            }
                          } on CourseServiceException catch (e) {
                            setDialogState(() => isCreating = false);
                            if (context.mounted) {
                              _showSnackBar(e.message, isError: true);
                            }
                          }
                        },
                  child: isCreating
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(strings.t('Crear')),
                ),
              ],
            );
          },
        );
      },
    );

    titleController.dispose();

    if (createdModule != null && mounted) {
      await _openEditor(createdModule);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = LocaleController.instance.strings;
    final isAuthor = _isAuthor;

    return Scaffold(
      appBar: AppBar(
        title: Text(_course?.title ?? strings.t('Temario del curso')),
        actions: [
          if (isAuthor) ...[
            FilterChip(
              label: Text(strings.t('Modo Editor')),
              selected: _isEditorMode,
              onSelected: (val) => setState(() => _isEditorMode = val),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
      floatingActionButton:
          (_isLoading || _course == null || !isAuthor || !_isEditorMode)
              ? null
              : FloatingActionButton.extended(
                  onPressed: _isMutating ? null : _openAddMenu,
                  icon: const Icon(Icons.add),
                  label: Text(strings.t('Agregar')),
                ),
      body: _buildBody(theme),
    );
  }

  Widget _buildBody(ThemeData theme) {
    final strings = LocaleController.instance.strings;
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null || _course == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _errorMessage ?? 'No se pudo cargar el temario.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _loadSyllabus,
                child: Text(strings.t('Reintentar')),
              ),
            ],
          ),
        ),
      );
    }

    final modules = _course!.modules;
    final totalCount = modules.length;
    final completedCount = modules.where((m) => m.isCompleted).length;
    final examCount = modules.where((m) => m.isExam).length;
    final regularCount = totalCount - examCount;
    final progressRatio = totalCount == 0 ? 0.0 : completedCount / totalCount;
    final percent = (progressRatio * 100).round();

    return RefreshIndicator(
      onRefresh: _loadSyllabus,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          Card(
            elevation: 1,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _course!.title,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '$regularCount ${strings.t('módulos')} • $examCount ${strings.t('exámenes')}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${strings.t('Progreso')}: $completedCount / $totalCount',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '$percent%',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: progressRatio,
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  if (totalCount > 0 && completedCount >= totalCount) ...[
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed:
                          _isIssuingCertificate ? null : _openCertificate,
                      icon: _isIssuingCertificate
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.workspace_premium),
                      label: Text(strings.t('Obtener / Ver Certificado')),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (!_hasCourseAccess(_course!)) ...[
            Card(
              color: theme.colorScheme.primaryContainer.withValues(alpha: 0.45),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: theme.colorScheme.primary),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.lock_outline,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            strings.t('Curso de pago — Desbloquea todos los módulos'),
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: _isPurchasing
                          ? null
                          : () => _purchaseCourse(_course!),
                      icon: _isPurchasing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.shopping_cart_checkout),
                      label: Text(
                        '${strings.t('Comprar curso')} — \$${_course!.price.toStringAsFixed(2)} ${strings.t('MXN')}',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (modules.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Text(
                strings.t('Este curso no tiene módulos aún.\nPulsa "+ Agregar" para crear el primero.'),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge,
              ),
            )
          else
            ...List.generate(modules.length, (index) {
              final item = modules[index];
              final unlocked = _isUnlocked(_course!, modules, index);
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _SyllabusItemCard(
                  item: item,
                  index: index,
                  totalCount: modules.length,
                  unlocked: unlocked,
                  editorBypassLocks:
                      _isEditorMode && _hasCourseAccess(_course!),
                  showEditorActions: _isAuthor && _isEditorMode,
                  isMutating: _isMutating,
                  onTap: () => _openModule(_course!, item, unlocked),
                  onEdit: () => _openEditor(item),
                  onMoveUp: () => _moveModule(modules, index, -1),
                  onMoveDown: () => _moveModule(modules, index, 1),
                  onDelete: () => _confirmDeleteModule(item),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _SyllabusItemCard extends StatelessWidget {
  final CourseModule item;
  final int index;
  final int totalCount;
  final bool unlocked;
  final bool editorBypassLocks;
  final bool showEditorActions;
  final bool isMutating;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;
  final VoidCallback onDelete;

  const _SyllabusItemCard({
    required this.item,
    required this.index,
    required this.totalCount,
    required this.unlocked,
    required this.editorBypassLocks,
    required this.showEditorActions,
    required this.isMutating,
    required this.onTap,
    required this.onEdit,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = LocaleController.instance.strings;
    final colorScheme = theme.colorScheme;
    final visuallyLocked = !unlocked && !editorBypassLocks;

    return Opacity(
      opacity: visuallyLocked ? 0.62 : 1.0,
      child: Card(
        elevation: 1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: item.isExam
                ? colorScheme.tertiary.withValues(alpha: 0.45)
                : colorScheme.outlineVariant,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      backgroundColor: item.isCompleted
                          ? Colors.green.withValues(alpha: 0.16)
                          : (item.isExam
                                ? colorScheme.tertiaryContainer
                                : colorScheme.primaryContainer),
                      child: Icon(
                        visuallyLocked
                            ? Icons.lock_outline
                            : (item.isCompleted
                                  ? Icons.check_circle
                                  : (item.isExam
                                        ? Icons.quiz_outlined
                                        : Icons.menu_book_outlined)),
                        color: visuallyLocked
                            ? colorScheme.onSurfaceVariant
                            : (item.isCompleted
                                  ? Colors.green.shade700
                                  : (item.isExam
                                        ? colorScheme.onTertiaryContainer
                                        : colorScheme.onPrimaryContainer)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              Chip(
                                label: Text(
                                  strings.t(item.isExam ? 'EXAMEN' : 'MÓDULO'),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: item.isExam
                                        ? colorScheme.onTertiaryContainer
                                        : colorScheme.onPrimaryContainer,
                                  ),
                                ),
                                backgroundColor: item.isExam
                                    ? colorScheme.tertiaryContainer
                                    : colorScheme.primaryContainer,
                                visualDensity: VisualDensity.compact,
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                              ),
                              _SyllabusStatusChip(
                                isCompleted: item.isCompleted,
                                unlocked: unlocked,
                              ),
                              if (!item.isPublished)
                                Chip(
                                  label: Text(
                                    strings.t('Borrador'),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.amber.shade900,
                                    ),
                                  ),
                                  backgroundColor:
                                      Colors.amber.withValues(alpha: 0.2),
                                  visualDensity: VisualDensity.compact,
                                  materialTapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${index + 1}. ${item.title}',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          if (item.isExam)
                            Text(
                              '${strings.t('Mín.')} ${item.passingScore}%'
                              '${item.bestScore > 0 ? ' • ${strings.t('Mejor:')} ${item.bestScore}%' : ''}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            )
                          else
                            Text(
                              '${item.blocksCount} ${strings.t('bloques publicados')}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (showEditorActions) ...[
                  const Divider(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      IconButton(
                        tooltip: strings.t('Editar contenido'),
                        visualDensity: VisualDensity.compact,
                        onPressed: isMutating ? null : onEdit,
                        icon: const Icon(Icons.edit_note),
                      ),
                      IconButton(
                        tooltip: strings.t('Subir'),
                        visualDensity: VisualDensity.compact,
                        onPressed:
                            (isMutating || index == 0) ? null : onMoveUp,
                        icon: const Icon(Icons.arrow_upward),
                      ),
                      IconButton(
                        tooltip: strings.t('Bajar'),
                        visualDensity: VisualDensity.compact,
                        onPressed: (isMutating || index == totalCount - 1)
                            ? null
                            : onMoveDown,
                        icon: const Icon(Icons.arrow_downward),
                      ),
                      IconButton(
                        tooltip: strings.t('Eliminar'),
                        visualDensity: VisualDensity.compact,
                        onPressed: isMutating ? null : onDelete,
                        icon: Icon(
                          Icons.delete_outline,
                          color: colorScheme.error,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SyllabusStatusChip extends StatelessWidget {
  final bool isCompleted;
  final bool unlocked;

  const _SyllabusStatusChip({
    required this.isCompleted,
    required this.unlocked,
  });

  @override
  Widget build(BuildContext context) {
    final strings = LocaleController.instance.strings;
    if (isCompleted) {
      return Chip(
        label: Text(
          strings.t('Completado'),
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: Colors.green.shade800,
          ),
        ),
        backgroundColor: Colors.green.withValues(alpha: 0.15),
        visualDensity: VisualDensity.compact,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      );
    }

    if (unlocked) {
      return Chip(
        label: Text(
          strings.t('Disponible'),
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
        backgroundColor:
            Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.4),
        visualDensity: VisualDensity.compact,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      );
    }

    return Chip(
      label: Text(
        strings.t('Bloqueado'),
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
      ),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}
