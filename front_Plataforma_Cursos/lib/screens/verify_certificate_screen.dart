import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../core/locale_controller.dart';
import '../models/certificate_model.dart';
import '../services/certificate_service.dart';

class VerifyCertificateScreen extends StatefulWidget {
  final CertificateService certificateService;

  const VerifyCertificateScreen({
    super.key,
    required this.certificateService,
  });

  @override
  State<VerifyCertificateScreen> createState() =>
      _VerifyCertificateScreenState();
}

class _VerifyCertificateScreenState extends State<VerifyCertificateScreen> {
  final _formKey = GlobalKey<FormState>();
  final _hashController = TextEditingController();
  bool _isVerifying = false;
  CertificateVerificationResult? _result;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    LocaleController.instance.locale.addListener(_onLocaleChanged);
  }

  @override
  void dispose() {
    LocaleController.instance.locale.removeListener(_onLocaleChanged);
    _hashController.dispose();
    super.dispose();
  }

  void _onLocaleChanged() {
    if (mounted) setState(() {});
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (text != null && text.isNotEmpty) {
      setState(() {
        _hashController.text = text;
      });
    }
  }

  Future<void> _verify() async {
    if (_isVerifying) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _isVerifying = true;
      _errorMessage = null;
      _result = null;
    });

    try {
      final res = await widget.certificateService.verifyCertificate(
        _hashController.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _result = res;
        _isVerifying = false;
      });
    } on CertificateServiceException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isVerifying = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = LocaleController.instance.strings;

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.t('Verificar Certificado')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            strings.t('Ingresa el hash criptográfico (0x...) de un certificado para validar su autenticidad en el registro.'),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _hashController,
                  enabled: !_isVerifying,
                  autocorrect: false,
                  enableSuggestions: false,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: strings.t('Hash del certificado (0x...)'),
                    hintText: '0x...',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      tooltip: strings.t('Pegar del portapapeles'),
                      onPressed: _isVerifying ? null : _pasteFromClipboard,
                      icon: const Icon(Icons.paste),
                    ),
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return strings.t('Ingresa el código hash del certificado');
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: _isVerifying ? null : _verify,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  icon: _isVerifying
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.verified_user_outlined),
                  label: Text(strings.t('Verificar autenticidad')),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          if (_errorMessage != null)
            Card(
              color: theme.colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  strings.t(_errorMessage!),
                  style: TextStyle(color: theme.colorScheme.onErrorContainer),
                ),
              ),
            )
          else if (_result != null)
            _buildResultCard(theme, strings, _result!),
        ],
      ),
    );
  }

  Widget _buildResultCard(ThemeData theme, AppStrings strings, CertificateVerificationResult res) {
    if (!res.verified) {
      return Card(
        color: theme.colorScheme.errorContainer.withValues(alpha: 0.6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: theme.colorScheme.error),
        ),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Icon(Icons.cancel_outlined, color: theme.colorScheme.error, size: 36),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.t('Certificado No Válido'),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.error,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      res.message != null && res.message!.isNotEmpty
                          ? strings.t(res.message!)
                          : strings.t('El código no corresponde a ningún certificado emitido.'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Card(
      color: Colors.green.withValues(alpha: 0.1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.green.shade600, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.verified_rounded, color: Colors.green.shade700, size: 34),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    strings.t('Certificado Auténtico'),
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Colors.green.shade800,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 22),
            Text(
              '${strings.t('Estudiante:')} @${res.studentName ?? ''}',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${strings.t('Curso completado:')} ${res.courseTitle ?? ''}',
              style: theme.textTheme.bodyLarge,
            ),
            if (res.issuedAt != null) ...[
              const SizedBox(height: 6),
              Text(
                '${strings.t('Fecha de emisión:')} ${_formatDate(res.issuedAt!)}',
                style: theme.textTheme.bodyMedium,
              ),
            ],
            const SizedBox(height: 6),
            Text(
              '${strings.t('Registro:')} ${res.registry ?? 'Neon Ledger (Ethereum-ready SHA-256)'}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (res.certificateHash != null) ...[
              const SizedBox(height: 10),
              SelectableText(
                res.certificateHash!,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontFamily: 'monospace',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
