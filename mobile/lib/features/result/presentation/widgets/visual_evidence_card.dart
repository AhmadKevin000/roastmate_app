import 'dart:io';

import 'package:flutter/material.dart';

import '../../../../core/theme/roastmate_colors.dart';
import '../../../../core/theme/roastmate_text.dart';
import '../../../../core/theme/roastmate_spacing.dart';
import '../../../../core/theme/roastmate_radius.dart';
import '../../../../core/widgets/analysis_image.dart';
import '../../../../shared/models/analysis_result.dart';
import 'photo_unavailable_state.dart';

class VisualEvidenceCard extends StatefulWidget {
  final InspectionResult result;

  /// Foto analisis (`analyses.image_path`) — URL Cloudinary atau path lokal.
  final String? imagePath;

  const VisualEvidenceCard({super.key, required this.result, this.imagePath});

  @override
  State<VisualEvidenceCard> createState() => _VisualEvidenceCardState();
}

class _VisualEvidenceCardState extends State<VisualEvidenceCard> {
  ImageStream? _stream;
  ImageStreamListener? _listener;
  String? _resolvedPath;
  Size? _imageSize;
  bool _imageLoadFailed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _attachImageStream();
  }

  @override
  void didUpdateWidget(covariant VisualEvidenceCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imagePath != widget.imagePath) {
      _detachImageStream();
      _resolvedPath = null;
      _imageSize = null;
      _imageLoadFailed = false;
      _attachImageStream();
    }
  }

  @override
  void dispose() {
    _detachImageStream();
    super.dispose();
  }

  void _attachImageStream() {
    final path = widget.imagePath?.trim();
    if (path == null || path.isEmpty || path == _resolvedPath) return;

    _detachImageStream();
    _resolvedPath = path;

    final ImageProvider provider = path.startsWith('http')
        ? NetworkImage(path)
        : FileImage(File(path));
    final stream = provider.resolve(createLocalImageConfiguration(context));
    final listener = ImageStreamListener((info, _) {
      if (!mounted) return;
      final size = Size(
        info.image.width.toDouble(),
        info.image.height.toDouble(),
      );
      if (_imageSize != size) setState(() => _imageSize = size);
    }, onError: (_, _) => _markImageFailed());
    stream.addListener(listener);
    _stream = stream;
    _listener = listener;
  }

  void _detachImageStream() {
    final stream = _stream;
    final listener = _listener;
    if (stream != null && listener != null) {
      stream.removeListener(listener);
    }
    _stream = null;
    _listener = null;
  }

  void _markImageFailed() {
    if (!mounted || _imageLoadFailed) return;
    setState(() => _imageLoadFailed = true);
  }

  void _scheduleImageFailed() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _markImageFailed();
    });
  }

  @override
  Widget build(BuildContext context) {
    final path = widget.imagePath?.trim();
    final hasPath = path != null && path.isNotEmpty;
    final hasImage = hasPath && !_imageLoadFailed;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: RoastmateSpacing.lg),
      padding: const EdgeInsets.all(RoastmateSpacing.lg),
      decoration: BoxDecoration(
        color: RoastmateColors.surface,
        borderRadius: BorderRadius.circular(RoastmateRadius.large),
        border: Border.all(color: RoastmateColors.borderDefault),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.center_focus_strong_outlined,
                    size: 16,
                    color: RoastmateColors.textSecondary,
                  ),
                  const SizedBox(width: RoastmateSpacing.sm),
                  Text(
                    'Bukti Visual Klasifikasi',
                    style: RoastmateText.labelSm.copyWith(
                      color: RoastmateColors.textSecondary,
                    ),
                  ),
                ],
              ),
              Text(
                widget.result.modelVersion,
                style: RoastmateText.labelSm.copyWith(
                  color: RoastmateColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: RoastmateSpacing.md),
          ClipRRect(
            borderRadius: BorderRadius.circular(RoastmateRadius.small),
            child: AspectRatio(
              aspectRatio: 1.35,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (!hasPath)
                    const PhotoUnavailableState(
                      reason: 'Foto gagal diunggah ke cloud',
                    )
                  else if (_imageLoadFailed)
                    const PhotoUnavailableState(
                      reason: 'Foto tidak bisa dimuat',
                    )
                  else
                    _buildImage(path),
                  if (hasImage && _imageSize != null)
                    Positioned(
                      bottom: 8,
                      right: 8,
                      child: InkWell(
                        onTap: () => _showFullScreenImage(path),
                        borderRadius: BorderRadius.circular(
                          RoastmateRadius.full,
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: RoastmateColors.surfaceInverse.withValues(
                              alpha: 0.8,
                            ),
                            borderRadius: BorderRadius.circular(
                              RoastmateRadius.full,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.zoom_in,
                                size: 16,
                                color: RoastmateColors.surface,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Ketuk perbesar',
                                style: RoastmateText.labelSm.copyWith(
                                  color: RoastmateColors.surface,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImage(String path) {
    if (path.startsWith('http')) {
      return Image.network(
        path,
        fit: BoxFit.cover,
        loadingBuilder: (_, child, progress) =>
            progress == null ? child : const _ImageLoadingState(),
        errorBuilder: (_, _, _) {
          _scheduleImageFailed();
          return const PhotoUnavailableState(reason: 'Foto tidak bisa dimuat');
        },
      );
    }
    return Image.file(
      File(path),
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) {
        _scheduleImageFailed();
        return const PhotoUnavailableState(reason: 'Foto tidak bisa dimuat');
      },
    );
  }

  void _showFullScreenImage(String path) {
    final imageSize = _imageSize;
    if (_imageLoadFailed || imageSize == null) return;

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: RoastmateColors.surfaceInverse,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            iconTheme: const IconThemeData(color: RoastmateColors.surface),
            elevation: 0,
          ),
          body: Center(
            child: InteractiveViewer(
              panEnabled: true,
              boundaryMargin: const EdgeInsets.all(20),
              minScale: 1,
              maxScale: 4,
              child: AspectRatio(
                aspectRatio: imageSize.aspectRatio,
                child: Stack(
                  fit: StackFit.expand,
                  children: [AnalysisImage(imagePath: path)],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ImageLoadingState extends StatelessWidget {
  const _ImageLoadingState();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: RoastmateColors.surfaceContainer,
      child: const Center(
        child: CircularProgressIndicator(color: RoastmateColors.primary),
      ),
    );
  }
}
