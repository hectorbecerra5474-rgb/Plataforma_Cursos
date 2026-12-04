import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_stripe/flutter_stripe.dart' hide Card;
import 'package:material_ui/material_ui.dart';
import '../core/locale_controller.dart';
import '../models/course_detail.dart';
import '../models/video_block_content.dart';
import '../services/auth_service.dart';
import '../services/course_service.dart';
import '../services/module_service.dart';
import '../services/payment_service.dart';
import '../widgets/blocks/text_block_widget.dart';
import '../widgets/blocks/video_block_widget.dart';
import 'course_syllabus_screen.dart';

class CourseCoverScreen extends StatefulWidget {
  final String courseId;
  final AuthUser user;
  final CourseService courseService;
  final ModuleService moduleService;
  final VoidCallback onLogout;

  const CourseCoverScreen({
    super.key,
    required this.courseId,
    required this.user,
    required this.courseService,
    required this.moduleService,
    required this.onLogout,
  });

  @override
  State<CourseCoverScreen> createState() => _CourseCoverScreenState();
}

class _CourseCoverScreenState extends State<CourseCoverScreen> {
  CourseDetail? _course;
  bool _isLoading = true;
  bool _isTogglingPublish = false;
  bool _isDeleting = false;
  bool _isPurchasing = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    LocaleController.instance.locale.addListener(_onLocaleChanged);
    _loadCourse();
  }

  @override
  void dispose() {
    LocaleController.instance.locale.removeListener(_onLocaleChanged);
    super.dispose();
  }

  void _onLocaleChanged() {
    if (!mounted) return;
    setState(() {});
    _loadCourse();
  }

  Future<void> _loadCourse() async {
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
        _errorMessage = 'No se pudo cargar la portada del curso.';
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

  Future<void> _togglePublish() async {
    final course = _course;
    if (course == null || _isTogglingPublish || !_isAuthor) return;
    setState(() => _isTogglingPublish = true);

    try {
      final updated = await widget.courseService.updateCourse(course.id, {
        'isPublished': !course.isPublished,
      });
      if (!mounted) return;
      setState(() => _isTogglingPublish = false);
      await _loadCourse();
      final strings = LocaleController.instance.strings;
      _showSnackBar(
        updated.isPublished
            ? strings.t('Curso publicado correctamente.')
            : strings.t('Curso marcado como borrador.'),
      );
    } on CourseServiceException catch (e) {
      if (!mounted) return;
      setState(() => _isTogglingPublish = false);
      _showSnackBar(e.message, isError: true);
    }
  }

  Future<void> _openCoverEditor() async {
    final course = _course;
    if (course == null || !_isAuthor) return;

    late CourseDetail rawCourse;
    try {
      rawCourse = await widget.courseService.getCourseDetail(
        course.id,
        translate: false,
      );
    } on CourseServiceException {
      rawCourse = course;
    }
    if (!mounted) return;

    final updated = await showModalBottomSheet<CourseDetail>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _CourseCoverEditorSheet(
        course: rawCourse,
        courseService: widget.courseService,
      ),
    );

    if (updated != null && mounted) {
      await _loadCourse();
      if (!mounted) return;
      _showSnackBar(
        LocaleController.instance.strings.t('Portada actualizada correctamente.'),
      );
    }
  }

  bool get _isAuthor {
    final course = _course;
    if (course == null) return false;
    return course.authorId == widget.user.id || widget.user.role == 'admin';
  }

  bool _hasCourseAccess(CourseDetail course) {
    return course.price <= 0 ||
        course.isPurchased ||
        course.authorId == widget.user.id ||
        widget.user.role == 'admin';
  }

  Future<void> _confirmDeleteCourse() async {
    final course = _course;
    if (course == null || _isDeleting || !_isAuthor) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Eliminar curso'),
        content: Text(
          '¿Estás seguro de eliminar "${course.title}"?\n\n'
          'Esta acción es irreversible y eliminará todos sus módulos, bloques, progreso y compras asociadas.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Eliminar curso'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isDeleting = true);
    try {
      await widget.courseService.deleteCourse(course.id);
      if (!mounted) return;
      _showSnackBar('Curso eliminado correctamente.');
      Navigator.of(context).pop(true);
    } on CourseServiceException catch (e) {
      if (!mounted) return;
      setState(() => _isDeleting = false);
      _showSnackBar(e.message, isError: true);
    }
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
      _showSnackBar('¡Compra completada! Curso desbloqueado.');
      await _loadCourse();
    } on StripeException catch (e) {
      if (!mounted) return;
      setState(() => _isPurchasing = false);
      final msg = e.error.code == FailureCode.Canceled
          ? 'Pago cancelado por el usuario.'
          : (e.error.localizedMessage ?? 'No se pudo completar el pago con tarjeta.');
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

  Future<void> _goToSyllabus() async {
    final course = _course;
    if (course == null) return;

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CourseSyllabusScreen(
          courseId: course.id,
          user: widget.user,
          courseService: widget.courseService,
          moduleService: widget.moduleService,
          onLogout: widget.onLogout,
        ),
      ),
    );

    if (mounted) {
      await _loadCourse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = LocaleController.instance.strings;
    final course = _course;

    return Scaffold(
      appBar: AppBar(
        title: Text(course?.title ?? strings.t('Portada del Curso')),
        actions: [
          if (course != null && _isAuthor) ...[
            IconButton(
              tooltip: strings.t('Eliminar curso'),
              onPressed: _isDeleting ? null : _confirmDeleteCourse,
              icon: Icon(
                Icons.delete_outline,
                color: theme.colorScheme.error,
              ),
            ),
            IconButton(
              tooltip: strings.t('Editar portada'),
              onPressed: _openCoverEditor,
              icon: const Icon(Icons.edit_outlined),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton.tonalIcon(
                onPressed: _isTogglingPublish ? null : _togglePublish,
                icon: _isTogglingPublish
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        course.isPublished
                            ? Icons.unpublished_outlined
                            : Icons.publish_rounded,
                      ),
                label: Text(
                  strings.t(course.isPublished ? 'Despublicar' : 'Publicar'),
                ),
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: course == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: _hasCourseAccess(course)
                    ? FilledButton.icon(
                        onPressed: _goToSyllabus,
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                        icon: const Icon(Icons.menu_book_rounded),
                        label: Text(strings.t('Ir al temario del curso')),
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          FilledButton.icon(
                            onPressed: _isPurchasing
                                ? null
                                : () => _purchaseCourse(course),
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                            ),
                            icon: _isPurchasing
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.shopping_cart_checkout),
                          label: Text(
                            '${strings.t('Comprar curso')} — \$${course.price.toStringAsFixed(2)} ${strings.t('MXN')}',
                          ),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: _goToSyllabus,
                            icon: const Icon(Icons.visibility_outlined),
                            label: Text(strings.t('Ver temario (vista previa)')),
                          ),
                        ],
                      ),
              ),
            ),
      body: _buildBody(theme, course),
    );
  }

  Widget _buildBody(ThemeData theme, CourseDetail? course) {
    final strings = LocaleController.instance.strings;
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null || course == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _errorMessage ?? 'Curso no encontrado.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _loadCourse,
                child: Text(strings.t('Reintentar')),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadCourse,
      child: _CourseCoverBody(course: course),
    );
  }
}

class _CourseCoverBody extends StatelessWidget {
  final CourseDetail course;

  const _CourseCoverBody({required this.course});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = LocaleController.instance.strings;
    final colorScheme = theme.colorScheme;
    final hasBanner =
        course.bannerUrl != null && course.bannerUrl!.trim().isNotEmpty;
    final promoVideoId = course.promoVideoUrl != null
        ? VideoBlockContent.extractYoutubeId(course.promoVideoUrl!)
        : null;
    final priceLabel = course.price <= 0
        ? strings.t('Gratis')
        : '\$${course.price.toStringAsFixed(2)} ${strings.t('MXN')}';

    return LayoutBuilder(
      builder: (context, constraints) {
        final horizontalPadding = constraints.maxWidth > 840
            ? (constraints.maxWidth - 780) / 2
            : 16.0;

        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            16,
            horizontalPadding,
            24,
          ),
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: hasBanner
                    ? Image.network(
                        course.bannerUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) =>
                            _CoverBannerFallback(colorScheme: colorScheme),
                      )
                    : _CoverBannerFallback(colorScheme: colorScheme),
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                Chip(
                  label: Text(
                    strings.t(course.isPublished ? 'Publicado' : 'Borrador'),
                    style: TextStyle(
                      color: course.isPublished
                          ? Colors.green.shade800
                          : Colors.amber.shade900,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  backgroundColor: course.isPublished
                      ? Colors.green.withValues(alpha: 0.15)
                      : Colors.amber.withValues(alpha: 0.2),
                ),
                Chip(
                  label: Text(
                    priceLabel,
                    style: TextStyle(
                      color: colorScheme.onSecondaryContainer,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  backgroundColor: colorScheme.secondaryContainer,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              course.title,
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            if (promoVideoId != null) ...[
              const SizedBox(height: 20),
              VideoBlockWidget(
                content: VideoBlockContent(
                  title: strings.t('Video promocional'),
                  url: course.promoVideoUrl!,
                  videoId: promoVideoId,
                ),
              ),
            ],
            const SizedBox(height: 20),
            Text(
              strings.t('Acerca de este curso'),
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            if (course.description != null &&
                course.description!.trim().isNotEmpty)
              TextBlockWidget(markdown: course.description!)
            else
              Text(
                strings.t('Este curso aún no tiene descripción de portada.'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _CoverBannerFallback extends StatelessWidget {
  final ColorScheme colorScheme;

  const _CoverBannerFallback({required this.colorScheme});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            colorScheme.primaryContainer,
            colorScheme.secondaryContainer,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Icon(
          Icons.school_rounded,
          size: 64,
          color: colorScheme.onPrimaryContainer.withValues(alpha: 0.75),
        ),
      ),
    );
  }
}

enum _CoverEditorTab { edit, preview }

class _CourseCoverEditorSheet extends StatefulWidget {
  final CourseDetail course;
  final CourseService courseService;

  const _CourseCoverEditorSheet({
    required this.course,
    required this.courseService,
  });

  @override
  State<_CourseCoverEditorSheet> createState() =>
      _CourseCoverEditorSheetState();
}

class _CourseCoverEditorSheetState extends State<_CourseCoverEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _bannerController;
  late final TextEditingController _videoController;
  late final TextEditingController _priceController;
  late final TextEditingController _descriptionController;

  _CoverEditorTab _tab = _CoverEditorTab.edit;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.course.title);
    _bannerController =
        TextEditingController(text: widget.course.bannerUrl ?? '');
    _videoController =
        TextEditingController(text: widget.course.promoVideoUrl ?? '');
    _priceController = TextEditingController(
      text: widget.course.price.toStringAsFixed(2),
    );
    _descriptionController =
        TextEditingController(text: widget.course.description ?? '');
  }

  @override
  void dispose() {
    _titleController.dispose();
    _bannerController.dispose();
    _videoController.dispose();
    _priceController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  CourseDetail _buildPreviewCourse() {
    final parsedPrice = double.tryParse(_priceController.text.trim()) ?? 0.0;
    return CourseDetail(
      id: widget.course.id,
      title: _titleController.text.trim().isEmpty
          ? widget.course.title
          : _titleController.text.trim(),
      description: _descriptionController.text,
      bannerUrl: _bannerController.text.trim().isEmpty
          ? null
          : _bannerController.text.trim(),
      promoVideoUrl: _videoController.text.trim().isEmpty
          ? null
          : _videoController.text.trim(),
      price: parsedPrice < 0 ? 0.0 : parsedPrice,
      isPublished: widget.course.isPublished,
      authorId: widget.course.authorId,
      modules: widget.course.modules,
    );
  }

  Future<void> _save() async {
    if (_isSaving) return;
    if (_tab == _CoverEditorTab.preview) {
      setState(() => _tab = _CoverEditorTab.edit);
      WidgetsBinding.instance.addPostFrameCallback((_) => _save());
      return;
    }

    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isSaving = true);
    final parsedPrice = double.tryParse(_priceController.text.trim()) ?? 0.0;

    try {
      final updated = await widget.courseService.updateCourse(
        widget.course.id,
        {
          'title': _titleController.text.trim(),
          'bannerUrl': _bannerController.text.trim(),
          'promoVideoUrl': _videoController.text.trim(),
          'price': parsedPrice,
          'description': _descriptionController.text,
        },
      );
      if (!mounted) return;
      Navigator.pop(context, updated);
    } on CourseServiceException catch (e) {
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

  Widget _buildPreviewContent(BuildContext context, CourseDetail preview) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final hasBanner =
        preview.bannerUrl != null && preview.bannerUrl!.trim().isNotEmpty;
    final promoVideoId = preview.promoVideoUrl != null
        ? VideoBlockContent.extractYoutubeId(preview.promoVideoUrl!)
        : null;
    final priceLabel = preview.price <= 0
        ? 'Gratis'
        : '\$${preview.price.toStringAsFixed(2)} USD';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: hasBanner
                ? Image.network(
                    preview.bannerUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) =>
                        _CoverBannerFallback(colorScheme: colorScheme),
                  )
                : _CoverBannerFallback(colorScheme: colorScheme),
          ),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: Chip(label: Text(priceLabel)),
        ),
        const SizedBox(height: 8),
        Text(
          preview.title,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        if (promoVideoId != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: colorScheme.outlineVariant),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.play_circle_fill_rounded,
                  size: 36,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Video promocional de YouTube',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'ID detectado: $promoVideoId',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        Text(
          LocaleController.instance.strings.t('Acerca de este curso'),
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        if (preview.description != null && preview.description!.trim().isNotEmpty)
          MarkdownBody(
            data: preview.description!,
            shrinkWrap: true,
          )
        else
          Text(
            LocaleController.instance.strings.t('Sin descripción de portada aún.'),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final sheetHeight = MediaQuery.of(context).size.height * 0.85;
    final strings = LocaleController.instance.strings;

    return SizedBox(
      height: sheetHeight,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, bottomInset + 16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                strings.t('Editar portada del curso'),
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 12),
              SegmentedButton<_CoverEditorTab>(
                segments: [
                  ButtonSegment<_CoverEditorTab>(
                    value: _CoverEditorTab.edit,
                    icon: Icon(Icons.edit_outlined),
                    label: Text(strings.t('Editar')),
                  ),
                  ButtonSegment<_CoverEditorTab>(
                    value: _CoverEditorTab.preview,
                    icon: Icon(Icons.visibility_outlined),
                    label: Text(strings.t('Vista previa')),
                  ),
                ],
                selected: {_tab},
                onSelectionChanged: _isSaving
                    ? null
                    : (s) => setState(() => _tab = s.first),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: SingleChildScrollView(
                  child: _tab == _CoverEditorTab.edit
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextFormField(
                              controller: _titleController,
                              enabled: !_isSaving,
                              decoration: InputDecoration(
                                labelText: strings.t('Título *'),
                                border: const OutlineInputBorder(),
                              ),
                              validator: (v) =>
                                  (v == null || v.trim().isEmpty)
                                      ? strings.t('El título es obligatorio')
                                      : null,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _bannerController,
                              enabled: !_isSaving,
                              keyboardType: TextInputType.url,
                              decoration: InputDecoration(
                                labelText: strings.t('URL de imagen banner (opcional)'),
                                hintText: 'https://ejemplo.com/banner.jpg',
                                border: const OutlineInputBorder(),
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                            if (_bannerController.text.trim().isNotEmpty) ...[
                              const SizedBox(height: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: SizedBox(
                                  height: 90,
                                  child: Image.network(
                                    _bannerController.text.trim(),
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => Center(
                                      child: Text(
                                        strings.t('No se pudo previsualizar el banner'),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _videoController,
                              enabled: !_isSaving,
                              keyboardType: TextInputType.url,
                              decoration: InputDecoration(
                                labelText:
                                    strings.t('URL de video promocional YouTube (opcional)'),
                                hintText: 'https://www.youtube.com/watch?v=...',
                                border: const OutlineInputBorder(),
                              ),
                              validator: (v) {
                                final trimmed = v?.trim() ?? '';
                                if (trimmed.isEmpty) return null;
                                if (VideoBlockContent.extractYoutubeId(
                                        trimmed) ==
                                    null) {
                                  return strings.t('URL de YouTube inválida');
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _priceController,
                              enabled: !_isSaving,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              decoration: InputDecoration(
                                labelText: strings.t('Precio (MXN, 0 = Gratis)'),
                                border: const OutlineInputBorder(),
                              ),
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) return null;
                                final parsed = double.tryParse(v.trim());
                                if (parsed == null || parsed < 0) {
                                  return strings.t('Ingresa un número válido mayor o igual a 0');
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _descriptionController,
                              enabled: !_isSaving,
                              maxLines: null,
                              minLines: 5,
                              keyboardType: TextInputType.multiline,
                              decoration: InputDecoration(
                                labelText: strings.t('Descripción de portada (Markdown)'),
                                alignLabelWithHint: true,
                                border: const OutlineInputBorder(),
                              ),
                            ),
                          ],
                        )
                      : _buildPreviewContent(context, _buildPreviewCourse()),
                ),
              ),
              const SizedBox(height: 12),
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
                    : Text(strings.t('Guardar cambios')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
