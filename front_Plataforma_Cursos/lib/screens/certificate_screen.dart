import 'dart:io';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import '../core/locale_controller.dart';
import '../models/certificate_model.dart';
import '../widgets/social_share_card_dialog.dart';

class CertificateScreen extends StatefulWidget {
  final CourseCertificate certificate;

  const CertificateScreen({super.key, required this.certificate});

  @override
  State<CertificateScreen> createState() => _CertificateScreenState();
}

class _CertificateScreenState extends State<CertificateScreen> {
  bool _isGeneratingPdf = false;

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

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  Future<void> _copyHash() async {
    await Clipboard.setData(
      ClipboardData(text: widget.certificate.certificateHash),
    );
    if (!mounted) return;
    final strings = LocaleController.instance.strings;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(strings.t('Hash criptográfico copiado al portapapeles.')),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _exportPdf() async {
    if (_isGeneratingPdf) return;
    setState(() => _isGeneratingPdf = true);

    try {
      final cert = widget.certificate;
      final strings = LocaleController.instance.strings;
      final doc = pw.Document();

      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4.landscape,
          margin: const pw.EdgeInsets.all(28),
          build: (pw.Context context) {
            return pw.Container(
              padding: const pw.EdgeInsets.all(28),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(
                  color: PdfColor.fromHex('#C9A227'),
                  width: 3,
                ),
                borderRadius: pw.BorderRadius.circular(12),
              ),
              child: pw.Column(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Column(
                    children: [
                      pw.Text(
                        strings.t('PLATAFORMA CURSOS'),
                        style: pw.TextStyle(
                          fontSize: 13,
                          fontWeight: pw.FontWeight.bold,
                          letterSpacing: 2,
                          color: PdfColor.fromHex('#3F51B5'),
                        ),
                      ),
                      pw.SizedBox(height: 10),
                      pw.Text(
                        strings.t('CERTIFICADO DE FINALIZACIÓN'),
                        style: pw.TextStyle(
                          fontSize: 26,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColor.fromHex('#1A1A2E'),
                        ),
                      ),
                    ],
                  ),
                  pw.Column(
                    children: [
                      pw.Text(
                        strings.t('Se otorga el presente certificado a:'),
                        style: const pw.TextStyle(
                          fontSize: 13,
                          color: PdfColors.grey700,
                        ),
                      ),
                      pw.SizedBox(height: 10),
                      pw.Text(
                        '@${cert.studentName}',
                        style: pw.TextStyle(
                          fontSize: 28,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColor.fromHex('#3F51B5'),
                        ),
                      ),
                      pw.SizedBox(height: 10),
                      pw.Text(
                        strings.t('Por haber completado exitosamente el 100% del curso:'),
                        style: const pw.TextStyle(
                          fontSize: 13,
                          color: PdfColors.grey700,
                        ),
                      ),
                      pw.SizedBox(height: 8),
                      pw.Text(
                        cert.courseTitle,
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(
                          fontSize: 20,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Expanded(
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              '${strings.t('Fecha de emisión:')} ${_formatDate(cert.issuedAt)}',
                              style: const pw.TextStyle(fontSize: 11),
                            ),
                            pw.SizedBox(height: 4),
                            pw.Text(
                              '${strings.t('Registro:')} ${cert.networkStatus}',
                              style: const pw.TextStyle(
                                fontSize: 10,
                                color: PdfColors.grey700,
                              ),
                            ),
                            pw.SizedBox(height: 6),
                            pw.Text(
                              '${strings.t('Hash SHA-256:')} ${cert.certificateHash}',
                              style: pw.TextStyle(
                                fontSize: 9,
                                font: pw.Font.courier(),
                                color: PdfColors.grey800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      pw.SizedBox(width: 20),
                      pw.Column(
                        children: [
                          pw.BarcodeWidget(
                            barcode: pw.Barcode.qrCode(),
                            data: cert.certificateHash,
                            width: 82,
                            height: 82,
                          ),
                          pw.SizedBox(height: 4),
                          pw.Text(
                            strings.t('Escanea para verificar'),
                            style: const pw.TextStyle(
                              fontSize: 8,
                              color: PdfColors.grey700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      );

      final bytes = await doc.save();
      final tempDir = await getTemporaryDirectory();
      final safeName = cert.studentName.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final pdfFile = File('${tempDir.path}/certificado_$safeName.pdf');
      await pdfFile.writeAsBytes(bytes, flush: true);

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(pdfFile.path)],
          text:
              'Certificado oficial de ${cert.courseTitle} — @${cert.studentName}',
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(LocaleController.instance.strings.t('No se pudo generar o compartir el PDF.')),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
    } finally {
      if (mounted) {
        setState(() => _isGeneratingPdf = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final cert = widget.certificate;
    final strings = LocaleController.instance.strings;

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.t('Certificado Oficial')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: Colors.amber.shade700,
                width: 2.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: colorScheme.shadow.withValues(alpha: 0.08),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade100,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.verified_rounded,
                    size: 42,
                    color: Colors.amber.shade800,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  strings.t('CERTIFICADO DE FINALIZACIÓN'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.bold,
                    color: colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  strings.t('Otorgado a'),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '@${cert.studentName}',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  strings.t('Por completar el 100% del curso'),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  cert.courseTitle,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 12),
                Chip(
                  avatar: const Icon(Icons.calendar_today, size: 16),
                  label: Text('${strings.t('Emitido:')} ${_formatDate(cert.issuedAt)}'),
                ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            strings.t('Hash Criptográfico (SHA-256)'),
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          IconButton(
                            tooltip: strings.t('Copiar hash'),
                            visualDensity: VisualDensity.compact,
                            onPressed: _copyHash,
                            icon: const Icon(Icons.copy, size: 18),
                          ),
                        ],
                      ),
                      SelectableText(
                        cert.certificateHash,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontFamily: 'monospace',
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        cert.networkStatus,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _isGeneratingPdf ? null : _exportPdf,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
            icon: _isGeneratingPdf
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.picture_as_pdf),
            label: Text(strings.t('Descargar / Compartir PDF')),
          ),
          const SizedBox(height: 12),
          FilledButton.tonalIcon(
            onPressed: () => SocialShareCardDialog.show(
              context,
              badgeTitle: strings.t('¡Curso Completado!'),
              highlightText: cert.courseTitle,
              subtitle: strings.t('Certificado verificado SHA-256'),
              username: cert.studentName,
            ),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
            icon: const Icon(Icons.share),
            label: Text(strings.t('Compartir logro en redes')),
          ),
        ],
      ),
    );
  }
}
