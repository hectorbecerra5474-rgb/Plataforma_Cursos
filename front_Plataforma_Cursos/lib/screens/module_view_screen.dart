import 'package:material_ui/material_ui.dart';
import '../models/course_module.dart';
import '../services/auth_service.dart';
import '../services/module_service.dart';
import '../widgets/blocks/block_renderer_widget.dart';
import 'module_editor_screen.dart';

class ModuleViewScreen extends StatefulWidget {
  final AuthUser user;
  final ModuleService moduleService;
  final String? moduleId;
  final VoidCallback onLogout;

  const ModuleViewScreen({
    super.key,
    required this.user,
    required this.moduleService,
    this.moduleId,
    required this.onLogout,
  });

  @override
  State<ModuleViewScreen> createState() => _ModuleViewScreenState();
}

class _ModuleViewScreenState extends State<ModuleViewScreen> {
  CourseModule? _module;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadModule();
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
    if (module == null) return;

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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_module?.title ?? 'Módulo'),
        actions: [
          if (_module != null)
            TextButton.icon(
              onPressed: _openEditor,
              icon: const Icon(Icons.edit_note),
              label: const Text('Editar módulo'),
            ),
          IconButton(
            tooltip: 'Cerrar sesión',
            onPressed: widget.onLogout,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: _buildBody(theme),
    );
  }

  Widget _buildBody(ThemeData theme) {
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
                _errorMessage!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _loadModule,
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar'),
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
              'Aún no hay bloques publicados en este módulo.',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Usa "Editar módulo" para agregar y publicar contenido.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadModule,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final horizontalPadding = constraints.maxWidth > 840
              ? (constraints.maxWidth - 780) / 2
              : 16.0;

          return ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPadding,
              vertical: 20,
            ),
            itemCount: blocks.length,
            separatorBuilder: (_, _) => const SizedBox(height: 16),
            itemBuilder: (context, index) {
              return BlockRendererWidget(block: blocks[index]);
            },
          );
        },
      ),
    );
  }
}
