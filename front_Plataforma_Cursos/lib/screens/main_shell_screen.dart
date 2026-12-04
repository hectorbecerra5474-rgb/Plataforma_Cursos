import 'package:material_ui/material_ui.dart';
import '../core/locale_controller.dart';
import '../services/auth_service.dart';
import '../services/certificate_service.dart';
import '../services/course_service.dart';
import '../services/module_service.dart';
import '../services/user_service.dart';
import 'achievements_screen.dart';
import 'course_catalog_screen.dart';
import 'my_courses_screen.dart';
import 'profile_screen.dart';

class MainShellScreen extends StatefulWidget {
  final AuthUser user;
  final AuthService authService;
  final UserService userService;
  final CourseService courseService;
  final ModuleService moduleService;
  final CertificateService certificateService;
  final ValueChanged<AuthUser> onUserUpdated;
  final VoidCallback onLogout;

  const MainShellScreen({
    super.key,
    required this.user,
    required this.authService,
    required this.userService,
    required this.courseService,
    required this.moduleService,
    required this.certificateService,
    required this.onUserUpdated,
    required this.onLogout,
  });

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    LocaleController.instance.locale.addListener(_onLocaleChanged);
  }

  @override
  void dispose() {
    LocaleController.instance.locale.removeListener(_onLocaleChanged);
    super.dispose();
  }

  void _onLocaleChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final strings = LocaleController.instance.strings;
    final Widget body;
    switch (_selectedIndex) {
      case 0:
        body = CourseCatalogScreen(
          user: widget.user,
          courseService: widget.courseService,
          moduleService: widget.moduleService,
          onLogout: widget.onLogout,
        );
        break;
      case 1:
        body = MyCoursesScreen(
          user: widget.user,
          userService: widget.userService,
          courseService: widget.courseService,
          moduleService: widget.moduleService,
          onLogout: widget.onLogout,
        );
        break;
      case 2:
        body = AchievementsScreen(
          user: widget.user,
          userService: widget.userService,
        );
        break;
      case 3:
      default:
        body = ProfileScreen(
          user: widget.user,
          authService: widget.authService,
          certificateService: widget.certificateService,
          onUserUpdated: widget.onUserUpdated,
          onLogout: widget.onLogout,
        );
        break;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.t('Plataforma de Cursos')),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton(
              onPressed: LocaleController.instance.toggle,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              child: Text(
                LocaleController.instance.isEnglish ? 'ES' : 'EN',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
      body: body,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) =>
            setState(() => _selectedIndex = index),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.explore_outlined),
            selectedIcon: const Icon(Icons.explore),
            label: strings.t('Explorar'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.school_outlined),
            selectedIcon: const Icon(Icons.school),
            label: strings.t('Mis Cursos'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.emoji_events_outlined),
            selectedIcon: const Icon(Icons.emoji_events),
            label: strings.t('Logros'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.person_outline),
            selectedIcon: const Icon(Icons.person),
            label: strings.t('Perfil'),
          ),
        ],
      ),
    );
  }
}
