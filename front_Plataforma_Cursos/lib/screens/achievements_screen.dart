import 'package:material_ui/material_ui.dart';
import '../core/locale_controller.dart';
import '../services/auth_service.dart';
import '../services/user_service.dart';
import '../widgets/social_share_card_dialog.dart';

class AchievementsScreen extends StatefulWidget {
  final AuthUser user;
  final UserService userService;

  const AchievementsScreen({
    super.key,
    required this.user,
    required this.userService,
  });

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  int _completedModulesCount = 0;
  int _completedCoursesCount = 0;
  List<Map<String, dynamic>> _achievements = const [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    LocaleController.instance.locale.addListener(_onLocaleChanged);
    _loadAchievements();
  }

  @override
  void dispose() {
    LocaleController.instance.locale.removeListener(_onLocaleChanged);
    super.dispose();
  }

  void _onLocaleChanged() {
    if (!mounted) return;
    setState(() {});
    _loadAchievements();
  }

  Future<void> _loadAchievements() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final data = await widget.userService.getMyAchievements();
      final stats = data['stats'];
      final rawList = data['achievements'];

      if (!mounted) return;
      setState(() {
        _completedModulesCount = stats is Map<String, dynamic>
            ? (stats['completedModulesCount'] as num?)?.toInt() ?? 0
            : 0;
        _completedCoursesCount = stats is Map<String, dynamic>
            ? (stats['completedCoursesCount'] as num?)?.toInt() ?? 0
            : 0;
        _achievements = rawList is List
            ? rawList.whereType<Map<String, dynamic>>().toList()
            : const [];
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
        _errorMessage = LocaleController.instance.strings.t('No se pudieron cargar los logros.');
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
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
              Text(_errorMessage!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _loadAchievements,
                child: Text(strings.t('Reintentar')),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadAchievements,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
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
                  Expanded(
                    child: _StatItem(
                      value: '$_completedModulesCount',
                      label: strings.t('Módulos completados'),
                      icon: Icons.task_alt_rounded,
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 44,
                    color: theme.colorScheme.outlineVariant,
                  ),
                  Expanded(
                    child: _StatItem(
                      value: '$_completedCoursesCount',
                      label: strings.t('Cursos dominados'),
                      icon: Icons.workspace_premium_outlined,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          ..._achievements.map((item) {
            final title = item['title']?.toString() ?? strings.t('Logro');
            final description = item['description']?.toString() ?? '';
            final current = (item['current'] as num?)?.toInt() ?? 0;
            final target = (item['target'] as num?)?.toInt() ?? 1;
            final unlocked = item['unlocked'] == true;
            final ratio = target == 0 ? 0.0 : (current / target).clamp(0.0, 1.0);

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                elevation: unlocked ? 2 : 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: unlocked
                        ? Colors.amber.shade600
                        : theme.colorScheme.outlineVariant,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 26,
                            backgroundColor: unlocked
                                ? Colors.amber.shade100
                                : theme.colorScheme.surfaceContainerHighest,
                            child: Icon(
                              unlocked
                                  ? Icons.emoji_events_rounded
                                  : Icons.lock_outline,
                              size: 28,
                              color: unlocked
                                  ? Colors.amber.shade800
                                  : theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  description,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      LinearProgressIndicator(
                        value: ratio,
                        minHeight: 7,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '$current / $target',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (unlocked)
                            FilledButton.tonalIcon(
                              onPressed: () => SocialShareCardDialog.show(
                                context,
                                  badgeTitle: strings.t('¡Logro desbloqueado!'),
                                highlightText: title,
                                subtitle: description,
                                username: widget.user.username,
                              ),
                              icon: const Icon(Icons.share, size: 18),
                              label: Text(strings.t('Compartir logro')),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final String value;
  final String label;
  final IconData icon;

  const _StatItem({
    required this.value,
    required this.label,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: theme.colorScheme.primary),
        const SizedBox(height: 6),
        Text(
          value,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
