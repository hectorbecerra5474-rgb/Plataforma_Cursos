import 'package:material_ui/material_ui.dart';
import '../core/locale_controller.dart';
import '../models/course_summary.dart';
import '../services/auth_service.dart';
import '../services/course_service.dart';
import '../services/module_service.dart';
import '../services/user_service.dart';
import 'course_cover_screen.dart';

enum _MyCoursesFilter { active, completed, acquired }

class MyCoursesScreen extends StatefulWidget {
  final AuthUser user;
  final UserService userService;
  final CourseService courseService;
  final ModuleService moduleService;
  final VoidCallback onLogout;

  const MyCoursesScreen({
    super.key,
    required this.user,
    required this.userService,
    required this.courseService,
    required this.moduleService,
    required this.onLogout,
  });

  @override
  State<MyCoursesScreen> createState() => _MyCoursesScreenState();
}

class _MyCoursesScreenState extends State<MyCoursesScreen> {
  _MyCoursesFilter _filter = _MyCoursesFilter.active;
  List<CourseSummary> _courses = const [];
  bool _isLoading = true;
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
      final courses = await widget.userService.getMyCourses();
      if (!mounted) return;
      setState(() {
        _courses = courses;
        _isLoading = false;
      });
    } on UserServiceException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'No se pudieron cargar tus cursos.';
        _isLoading = false;
      });
    }
  }

  List<CourseSummary> get _filteredCourses {
    switch (_filter) {
      case _MyCoursesFilter.active:
        return _courses.where((c) => !c.isCompleted).toList();
      case _MyCoursesFilter.completed:
        return _courses.where((c) => c.isCompleted).toList();
      case _MyCoursesFilter.acquired:
        return _courses.where((c) => c.isEnrolled || c.isPaid).toList();
    }
  }

  Future<void> _openCourse(String courseId) async {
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = LocaleController.instance.strings;

    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: SegmentedButton<_MyCoursesFilter>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment<_MyCoursesFilter>(
                  value: _MyCoursesFilter.active,
                  label: Text(
                    strings.t('Activos'),
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12),
                  ),
                ),
                ButtonSegment<_MyCoursesFilter>(
                  value: _MyCoursesFilter.completed,
                  label: Text(
                    strings.t('Completados'),
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12),
                  ),
                ),
                ButtonSegment<_MyCoursesFilter>(
                  value: _MyCoursesFilter.acquired,
                  label: Text(
                    strings.t('Adquiridos'),
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ],
              selected: {_filter},
              onSelectionChanged: (s) => setState(() => _filter = s.first),
            ),
          ),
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
              Text(_errorMessage!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _loadCourses,
                child: Text(strings.t('Reintentar')),
              ),
            ],
          ),
        ),
      );
    }

    final items = _filteredCourses;
    if (items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadCourses,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(32),
          children: [
            const SizedBox(height: 64),
            Icon(
              Icons.school_outlined,
              size: 56,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
              Text(
                strings.t('No hay cursos en esta categoría.'),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadCourses,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final course = items[index];
          return Card(
            elevation: 1,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => _openCourse(course.id),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            course.title,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        if (course.isCompleted)
                          Chip(
                            label: Text(
                              strings.t('Completado'),
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.green.shade800,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            backgroundColor: Colors.green.withValues(
                              alpha: 0.15,
                            ),
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                          )
                        else if (course.isPaid)
                          Chip(
                            label: Text(
                              strings.t('Adquirido'),
                              style: TextStyle(fontSize: 11),
                            ),
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    LinearProgressIndicator(
                      value: course.progressRatio,
                      minHeight: 7,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${course.completedModules} / ${course.totalModules} ${strings.t('módulos')}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
