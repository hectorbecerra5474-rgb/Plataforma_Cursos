import 'package:material_ui/material_ui.dart';
import '../core/locale_controller.dart';
import '../services/auth_service.dart';
import '../services/certificate_service.dart';
import 'verify_certificate_screen.dart';

class ProfileScreen extends StatefulWidget {
  final AuthUser user;
  final AuthService authService;
  final CertificateService certificateService;
  final ValueChanged<AuthUser> onUserUpdated;
  final VoidCallback onLogout;

  const ProfileScreen({
    super.key,
    required this.user,
    required this.authService,
    required this.certificateService,
    required this.onUserUpdated,
    required this.onLogout,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _usernameFormKey = GlobalKey<FormState>();
  final _passwordFormKey = GlobalKey<FormState>();

  late final TextEditingController _usernameController;
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _isUpdatingUsername = false;
  bool _isUpdatingPassword = false;

  @override
  void initState() {
    super.initState();
    _usernameController = TextEditingController(text: widget.user.username);
    LocaleController.instance.locale.addListener(_onLocaleChanged);
  }

  @override
  void dispose() {
    LocaleController.instance.locale.removeListener(_onLocaleChanged);
    _usernameController.dispose();
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _onLocaleChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user.username != widget.user.username) {
      _usernameController.text = widget.user.username;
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

  Future<void> _updateUsername() async {
    if (_isUpdatingUsername) return;
    if (!(_usernameFormKey.currentState?.validate() ?? false)) return;

    setState(() => _isUpdatingUsername = true);
    try {
      final data = await widget.authService.updateUsername(
        _usernameController.text.trim(),
      );
      final userJson = data['user'];
      if (userJson is Map<String, dynamic>) {
        widget.onUserUpdated(AuthUser.fromJson(userJson));
      }
      if (!mounted) return;
      _showSnackBar('Nombre de usuario actualizado.');
    } on AuthException catch (e) {
      _showSnackBar(e.message, isError: true);
    } finally {
      if (mounted) setState(() => _isUpdatingUsername = false);
    }
  }

  Future<void> _changePassword() async {
    if (_isUpdatingPassword) return;
    if (!(_passwordFormKey.currentState?.validate() ?? false)) return;

    setState(() => _isUpdatingPassword = true);
    try {
      await widget.authService.changePassword(
        currentPassword: _currentPasswordController.text,
        newPassword: _newPasswordController.text,
      );
      if (!mounted) return;
      _currentPasswordController.clear();
      _newPasswordController.clear();
      _confirmPasswordController.clear();
      _showSnackBar('Contraseña actualizada correctamente.');
    } on AuthException catch (e) {
      _showSnackBar(e.message, isError: true);
    } finally {
      if (mounted) setState(() => _isUpdatingPassword = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = LocaleController.instance.strings;
    final initial = widget.user.username.isNotEmpty
        ? widget.user.username[0].toUpperCase()
        : '?';

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            elevation: 1,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: theme.colorScheme.primaryContainer,
                    child: Text(
                      initial,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: theme.colorScheme.onPrimaryContainer,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '@${widget.user.username}',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Chip(
                          label: Text('${strings.t('Rol')}: ${widget.user.role}'),
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            elevation: 1,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _usernameFormKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      strings.t('Cambiar nombre de usuario'),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _usernameController,
                      enabled: !_isUpdatingUsername,
                      autocorrect: false,
                      enableSuggestions: false,
                      decoration: InputDecoration(
                        labelText: strings.t('Nuevo nombre de usuario'),
                        prefixIcon: Icon(Icons.person_outline),
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) {
                        final trimmed = v?.trim() ?? '';
                        if (trimmed.length < 3) return strings.t('Mínimo 3 caracteres');
                        if (RegExp(r'\s').hasMatch(trimmed)) {
                          return strings.t('No debe contener espacios');
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _isUpdatingUsername ? null : _updateUsername,
                      child: _isUpdatingUsername
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(strings.t('Actualizar nombre')),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            elevation: 1,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _passwordFormKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      strings.t('Cambiar contraseña'),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _currentPasswordController,
                      enabled: !_isUpdatingPassword,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: strings.t('Contraseña actual'),
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) => (v == null || v.isEmpty)
                          ? strings.t('Ingresa tu contraseña actual')
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _newPasswordController,
                      enabled: !_isUpdatingPassword,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: strings.t('Nueva contraseña'),
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) => (v == null || v.length < 6)
                          ? strings.t('Mínimo 6 caracteres')
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _confirmPasswordController,
                      enabled: !_isUpdatingPassword,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: strings.t('Confirmar nueva contraseña'),
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) => v != _newPasswordController.text
                          ? strings.t('Las contraseñas no coinciden')
                          : null,
                    ),
                    const SizedBox(height: 12),
                    FilledButton.tonal(
                      onPressed: _isUpdatingPassword ? null : _changePassword,
                      child: _isUpdatingPassword
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(strings.t('Actualizar contraseña')),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => VerifyCertificateScreen(
                    certificateService: widget.certificateService,
                  ),
                ),
              );
            },
            icon: const Icon(Icons.verified_outlined),
            label: Text(strings.t('Verificar certificado')),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: widget.onLogout,
            style: FilledButton.styleFrom(
              backgroundColor: theme.colorScheme.error,
              foregroundColor: theme.colorScheme.onError,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            icon: const Icon(Icons.logout),
            label: Text(strings.t('Cerrar sesión')),
          ),
        ],
      ),
    );
  }
}
