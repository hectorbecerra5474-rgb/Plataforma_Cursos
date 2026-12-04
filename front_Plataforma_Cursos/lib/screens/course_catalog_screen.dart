import 'package:material_ui/material_ui.dart';
import '../core/locale_controller.dart';
import '../models/course_summary.dart';
import '../services/auth_service.dart';
import '../services/course_service.dart';
import '../services/module_service.dart';
import 'course_cover_screen.dart';

class CourseCatalogScreen extends StatefulWidget {
  final AuthUser user;
  final CourseService courseService;
  final ModuleService moduleService;
  final VoidCallback onLogout;

  const CourseCatalogScreen({
    super.key,
    required this.user,
    required this.courseService,
    required this.moduleService,
    required this.onLogout,
  });

  @override
  State<CourseCatalogScreen> createState() => _CourseCatalogScreenState();
}

class _CourseCatalogScreenState extends State<CourseCatalogScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<CourseSummary> _courses = const [];
  bool _isLoading = true;
  bool _isSearching = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    LocaleController.instance.locale.addListener(_onLocaleChanged);
    _loadCourses();
  }

  @override
  void dispose() {
    LocaleController.instance.locale.removeListener(_onLocaleChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onLocaleChanged() {
    if (!mounted) return;
    setState(() {});
    _loadCourses();
  }

  Future<void> _loadCourses() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final courses = await widget.courseService.getCourses();
      if (!mounted) return;
      setState(() {
        _courses = courses;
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
        _errorMessage = 'No se pudieron cargar los cursos.';
        _isLoading = false;
      });
    }
  }

  List<CourseSummary> get _filteredCourses {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return _courses;
    return _courses
        .where((c) => c.title.toLowerCase().contains(query))
        .toList();
  }

  Future<void> _openCourseCover(String courseId) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CourseCoverScreen(
          courseId: courseId,
          user: widget.user,
          courseService: widget.courseService,
          moduleService: widget.moduleService,
          onLogout: widget.onLogout,
        ),
      ),
    );
    if (mounted) {
      await _loadCourses();
    }
  }

  Future<void> _openCreateCourseDialog() async {
    final formKey = GlobalKey<FormState>();
    final titleController = TextEditingController();
    final descController = TextEditingController();
    bool isCreating = false;

    final createdCourseId = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final strings = LocaleController.instance.strings;
            return AlertDialog(
              title: Text(strings.t('Nuevo curso')),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: titleController,
                        enabled: !isCreating,
                        decoration: InputDecoration(
                          labelText: strings.t('Título del curso *'),
                          hintText: strings.t('Ej. Lógica Proposicional'),
                          border: const OutlineInputBorder(),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? strings.t('El título es obligatorio')
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: descController,
                        enabled: !isCreating,
                        maxLines: 3,
                        decoration: InputDecoration(
                          labelText: strings.t('Descripción inicial (opcional)'),
                          border: const OutlineInputBorder(),
                        ),
                      ),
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
                                await widget.courseService.createCourse(
                              title: titleController.text.trim(),
                              description: descController.text.trim().isEmpty
                                  ? null
                                  : descController.text.trim(),
                            );
                            if (dialogContext.mounted) {
                              Navigator.pop(dialogContext, created.id);
                            }
                          } on CourseServiceException catch (e) {
                            setDialogState(() => isCreating = false);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(e.message),
                                  backgroundColor:
                                      Theme.of(context).colorScheme.error,
                                ),
                              );
                            }
                          }
                        },
                  child: isCreating
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Crear'),
                ),
              ],
            );
          },
        );
      },
    );

    titleController.dispose();
    descController.dispose();

    if (createdCourseId != null && mounted) {
      await _openCourseCover(createdCourseId);
    }
  }

  Widget _buildToolbar(AppStrings strings) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Row(
        children: [
          if (_isSearching)
            Expanded(
              child: TextField(
                controller: _searchController,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: strings.t('Buscar cursos por título...'),
                  border: InputBorder.none,
                ),
                onChanged: (_) => setState(() {}),
              ),
            )
          else
            Expanded(
              child: Text(
                strings.t('Explorar Cursos'),
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ),
          IconButton(
            tooltip: _isSearching
                ? strings.t('Cerrar búsqueda')
                : strings.t('Buscar curso'),
            onPressed: () {
              setState(() {
                _isSearching = !_isSearching;
                if (!_isSearching) {
                  _searchController.clear();
                }
              });
            },
            icon: Icon(_isSearching ? Icons.close : Icons.search),
          ),
          IconButton(
            tooltip: strings.t('Cerrar sesión'),
            onPressed: widget.onLogout,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = LocaleController.instance.strings;

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreateCourseDialog,
        icon: const Icon(Icons.add),
        label: Text(strings.t('Nuevo curso')),
      ),
      body: Column(
        children: [
          _buildToolbar(strings),
          Expanded(child: _buildBody(theme)),
        ],
      ),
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
              Text(_errorMessage!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _loadCourses,
                icon: const Icon(Icons.refresh),
                  label: Text(strings.t('Reintentar')),
              ),
            ],
          ),
        ),
      );
    }

    final courses = _filteredCourses;
    if (courses.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadCourses,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(32),
          children: [
            const SizedBox(height: 80),
            Icon(
              Icons.menu_book_outlined,
              size: 56,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
              Text(
                strings.t(_searchController.text.trim().isNotEmpty
                    ? 'No se encontraron cursos con ese título.'
                    : 'Aún no hay cursos disponibles.'),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadCourses,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final horizontalPadding = constraints.maxWidth > 840
              ? (constraints.maxWidth - 780) / 2
              : 16.0;

          return ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              16,
              horizontalPadding,
              96,
            ),
            itemCount: courses.length,
            separatorBuilder: (_, _) => const SizedBox(height: 14),
            itemBuilder: (context, index) {
              final course = courses[index];
              return _CourseCard(
                course: course,
                onTap: () => _openCourseCover(course.id),
              );
            },
          );
        },
      ),
    );
  }
}

class _CourseCard extends StatelessWidget {
  final CourseSummary course;
  final VoidCallback onTap;

  const _CourseCard({
    required this.course,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = LocaleController.instance.strings;
    final colorScheme = theme.colorScheme;
    final hasBanner =
        course.bannerUrl != null && course.bannerUrl!.trim().isNotEmpty;
    final priceText = course.price <= 0
        ? strings.t('Gratis')
        : '\$${course.price.toStringAsFixed(2)}';

    return Card(
      elevation: 1,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
      ),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: hasBanner
                  ? Image.network(
                      course.bannerUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) =>
                          _BannerFallback(colorScheme: colorScheme),
                    )
                  : _BannerFallback(colorScheme: colorScheme),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (!course.isPublished)
                        Chip(
                          label: Text(
                            strings.t('Borrador'),
                            style: TextStyle(
                              color: Colors.amber.shade900,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                          backgroundColor: Colors.amber.withValues(alpha: 0.2),
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                        ),
                      Chip(
                        label: Text(
                          priceText,
                          style: TextStyle(
                            color: colorScheme.onSecondaryContainer,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                        backgroundColor: colorScheme.secondaryContainer,
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    course.title,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (course.description != null &&
                      course.description!.trim().isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      course.description!.trim(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  LinearProgressIndicator(
                    value: course.progressRatio,
                    minHeight: 7,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${course.completedModules} / ${course.totalModules} ${strings.t('módulos')}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BannerFallback extends StatelessWidget {
  final ColorScheme colorScheme;

  const _BannerFallback({required this.colorScheme});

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
          size: 54,
          color: colorScheme.onPrimaryContainer.withValues(alpha: 0.75),
        ),
      ),
    );
  }
}
