import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';
import '../../core/locale_controller.dart';
import '../../models/video_block_content.dart';

class VideoBlockWidget extends StatefulWidget {
  final VideoBlockContent content;

  const VideoBlockWidget({super.key, required this.content});

  @override
  State<VideoBlockWidget> createState() => _VideoBlockWidgetState();
}

class _VideoBlockWidgetState extends State<VideoBlockWidget> {
  YoutubePlayerController? _controller;

  @override
  void initState() {
    super.initState();
    _initController();
  }

  @override
  void didUpdateWidget(covariant VideoBlockWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.content.videoId != widget.content.videoId) {
      _controller?.close();
      _initController();
    }
  }

  void _initController() {
    if (widget.content.videoId.isEmpty) {
      _controller = null;
      return;
    }
    _controller = YoutubePlayerController.fromVideoId(
      videoId: widget.content.videoId,
      autoPlay: false,
      params: const YoutubePlayerParams(
        showFullscreenButton: true,
        strictRelatedVideos: true,
      ),
    );
  }

  @override
  void dispose() {
    _controller?.close();
    super.dispose();
  }

  Future<void> _copyLink() async {
    final link = widget.content.url.isNotEmpty
        ? widget.content.url
        : 'https://www.youtube.com/watch?v=${widget.content.videoId}';
    await Clipboard.setData(ClipboardData(text: link));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(LocaleController.instance.strings.t('Enlace de YouTube copiado al portapapeles.')),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final hasTitle = widget.content.title.trim().isNotEmpty;
    final hasCaption = widget.content.caption.trim().isNotEmpty;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hasTitle) ...[
            Text(
              widget.content.title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
          ],
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: _controller == null
                ? _buildFallback(theme, colorScheme)
                : YoutubeValueBuilder(
                    controller: _controller,
                    builder: (context, value) {
                      if (value.hasError) {
                        return _buildFallback(theme, colorScheme);
                      }
                      return AspectRatio(
                        aspectRatio: 16 / 9,
                        child: YoutubePlayer(
                          controller: _controller!,
                          aspectRatio: 16 / 9,
                        ),
                      );
                    },
                  ),
          ),
          if (hasCaption) ...[
            const SizedBox(height: 10),
            Text(
              widget.content.caption,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFallback(ThemeData theme, ColorScheme colorScheme) {
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: Container(
        color: colorScheme.surfaceContainerHighest,
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.ondemand_video_outlined,
              size: 40,
              color: colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 8),
            Text(
              widget.content.videoId.isNotEmpty
                  ? '${LocaleController.instance.strings.t('Video ID:')} ${widget.content.videoId}'
                  : LocaleController.instance.strings.t('No se pudo cargar el video'),
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _copyLink,
              icon: const Icon(Icons.copy, size: 18),
              label: Text(LocaleController.instance.strings.t('Copiar enlace')),
            ),
          ],
        ),
      ),
    );
  }
}
