import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:material_ui/material_ui.dart';
import 'core/api_client.dart';
import 'core/locale_controller.dart';
import 'screens/login_screen.dart';
import 'screens/main_shell_screen.dart';
import 'services/auth_service.dart';
import 'services/certificate_service.dart';
import 'services/course_service.dart';
import 'services/module_service.dart';
import 'services/user_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: '.env');
  Stripe.publishableKey = const String.fromEnvironment(
    'STRIPE_PUBLISHABLE_KEY',
    defaultValue:
        'pk_test_51UiTZhJPIIdb1wCc7ZlLdTQr3PAUrqGAf2AaQXsLTDMvIpYjE59MnaribAHage8wVquYfBfSE7k3FqSMrkwNub5t00VWToKuW3',
  );
  await Stripe.instance.applySettings();
  runApp(const PlataformaCursosApp());
}

class PlataformaCursosApp extends StatefulWidget {
  const PlataformaCursosApp({super.key});

  @override
  State<PlataformaCursosApp> createState() => _PlataformaCursosAppState();
}

class _PlataformaCursosAppState extends State<PlataformaCursosApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  late final AuthService _authService;
  late final UserService _userService;
  late final CourseService _courseService;
  late final ModuleService _moduleService;
  late final CertificateService _certificateService;
  AuthUser? _currentUser;
  bool _checkingSession = true;

  @override
  void initState() {
    super.initState();
    final apiClient = ApiClient(onUnauthorized: _handleUnauthorized);
    _authService = AuthService(apiClient: apiClient);
    _userService = UserService(apiClient: apiClient);
    _courseService = CourseService(apiClient: apiClient);
    _moduleService = ModuleService(apiClient: apiClient);
    _certificateService = CertificateService(apiClient: apiClient);
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    try {
      final user = await _authService.getCurrentUser();
      if (!mounted) return;
      setState(() {
        _currentUser = user;
        _checkingSession = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _currentUser = null;
        _checkingSession = false;
      });
    }
  }

  void _handleUnauthorized() {
    if (!mounted) return;
    setState(() => _currentUser = null);
    _navigatorKey.currentState?.popUntil((route) => route.isFirst);
  }

  Future<void> _handleLogout() async {
    await _authService.logout();
    if (!mounted) return;
    setState(() => _currentUser = null);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: LocaleController.instance.strings.t('Plataforma de Cursos'),
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
      ),
      home: _checkingSession
          ? const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            )
          : _currentUser != null
              ? MainShellScreen(
                  user: _currentUser!,
                  authService: _authService,
                  userService: _userService,
                  courseService: _courseService,
                  moduleService: _moduleService,
                  certificateService: _certificateService,
                  onUserUpdated: (updated) =>
                      setState(() => _currentUser = updated),
                  onLogout: _handleLogout,
                )
              : LoginScreen(
                  authService: _authService,
                  onAuthenticated: (user) =>
                      setState(() => _currentUser = user),
                ),
    );
  }
}
