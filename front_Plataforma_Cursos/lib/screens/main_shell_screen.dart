import 'package:material_ui/material_ui.dart';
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
  Widget build(BuildContext context) {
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
      body: body,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) =>
            setState(() => _selectedIndex = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore),
            label: 'Explorar',
          ),
          NavigationDestination(
            icon: Icon(Icons.school_outlined),
            selectedIcon: Icon(Icons.school),
            label: 'Mis Cursos',
          ),
          NavigationDestination(
            icon: Icon(Icons.emoji_events_outlined),
            selectedIcon: Icon(Icons.emoji_events),
            label: 'Logros',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Perfil',
          ),
        ],
      ),
    );
  }
}
