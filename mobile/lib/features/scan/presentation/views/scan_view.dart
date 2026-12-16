import 'dart:math' as math;
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/theme/roastmate_colors.dart';
import '../../../../core/theme/roastmate_text.dart';
import '../../../../core/widgets/roastmate_app_bar.dart';
import '../../../../inference/batch_aggregation.dart';
import '../../../../inference/inference_pipeline.dart';
import '../../../analysis/data/sources/analysis_repository.dart';
import '../../../analysis/data/sources/reason_template_source.dart';
import '../../../analysis/data/sources/recommendation_resolver.dart';
import '../../../analysis/domain/batch_result_builder.dart';
import '../../../brew/presentation/viewmodels/brew_view_model.dart';
import '../../data/scan_queue.dart';
import '../../data/scan_save_service.dart';
import '../../data/scan_upload_service.dart';
import '../viewmodels/scan_setup_view_model.dart';
import '../viewmodels/scan_view_model.dart';
import '../widgets/analyzing_overlay.dart';

/// Screen UI untuk "Scan Kamera" pada aplikasi Roastmate.
/// Terintegrasi dengan Riverpod 2.x & CameraController (MVVM Architecture).
class CameraScreen extends ConsumerStatefulWidget {
  final String? coffeeName;
  const CameraScreen({super.key, this.coffeeName});

  @override
  ConsumerState<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends ConsumerState<CameraScreen> {
  /// True saat simulasi analisis ML berjalan (setelah shutter ditekan).
  bool _isAnalyzing = false;

  @override
  Widget build(BuildContext context) {
    // Membaca state kamera dari Riverpod ViewModel
    final cameraState = ref.watch(cameraViewModelProvider);
    final cameraVM = ref.read(cameraViewModelProvider.notifier);

    // Back diblok selama analisis berjalan: keluar di tengah jalan membuat
    // hasil analisis dibuang diam-diam dan kamera tidak kembali bersih.
    return PopScope(
      canPop: !_isAnalyzing,
      child: Scaffold(
        backgroundColor: RoastmateColors.background,
        appBar: const RoastmateAppBar(title: 'Scan Biji Kopi'),
        body: Stack(
          fit: StackFit.expand,
          children: [
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: RoastmateColors.surfaceInverse,
                    borderRadius: BorderRadius.circular(32),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.15),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      // Area Pemindaian Kamera (Viewfinder + Overlay)
                      Expanded(
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            // 1. Tampilan Kamera Asli (CameraPreview) atau Placeholder Latar Belakang
                            Positioned.fill(
                              child: _CameraLivePreview(state: cameraState),
                            ),

                            // 2. Baris Tombol Atas (Close, Batch Pill, Light)
                            Positioned(
                              top: 16,
                              left: 16,
                              right: 16,
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  // Tombol Close (X)
                                  _IconButtonCircle(
                                    icon: Icons.close,
                                    onTap: () {
                                      if (context.canPop()) {
                                        context.pop();
                                      }
                                    },
                                  ),

                                  // Badge "Scan Batch Kopi"
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(
                                        0xFF2C231E,
                                      ).withValues(alpha: 0.75),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: 0.15,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 8,
                                          height: 8,
                                          decoration: const BoxDecoration(
                                            color: Color(0xFF4ADE80),
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          'Scan Batch Kopi',
                                          style: RoastmateText.labelMd.copyWith(
                                            color: Colors.white,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),

                                  // Tombol Lightbulb / Lampu Pencerah
                                  _IconButtonCircle(
                                    icon: cameraState.isLightOn
                                        ? Icons.lightbulb
                                        : Icons.lightbulb_outline,
                                    iconColor: cameraState.isLightOn
                                        ? const Color(0xFFFDE047)
                                        : Colors.white,
                                    onTap: () => cameraVM.toggleLight(),
                                  ),
                                ],
                              ),
                            ),

                            // 3. Petunjuk & Indikator Pencahayaan (Di Atas Frame Kotak)
                            Positioned(
                              top: 72,
                              child: Column(
                                children: [
                                  // Teks Instruksi: "Arahkan kamera ke biji kopi..."
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(
                                        0xFF231B17,
                                      ).withValues(alpha: 0.8),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: 0.15,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.crop_free_rounded,
                                          color: Colors.white70,
                                          size: 16,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          'Arahkan kamera ke biji kopi yang terlihat',
                                          style: RoastmateText.bodySm.copyWith(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),

                                  const SizedBox(height: 8),

                                  // Badge Indikator "Pencahayaan Baik"
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(
                                        0xFF166534,
                                      ).withValues(alpha: 0.65),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: const Color(
                                          0xFF22C55E,
                                        ).withValues(alpha: 0.5),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.check_circle_outline_rounded,
                                          color: Color(0xFF86EFAC),
                                          size: 15,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'Pencahayaan Baik',
                                          style: RoastmateText.bodySm.copyWith(
                                            color: const Color(0xFF86EFAC),
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // 4. Frame Area Pemindaian (Cutout Siku Putih & Target Circle)
                            Center(
                              child: Container(
                                width: 260,
                                height: 260,
                                margin: const EdgeInsets.only(top: 10),
                                child: Stack(
                                  children: [
                                    // Siku-siku Putih di 4 Sudut Viewfinder
                                    Positioned.fill(
                                      child: CustomPaint(
                                        painter: ViewfinderCornerPainter(),
                                      ),
                                    ),

                                    // Dotted Target Circle di Tengah
                                    Center(
                                      child: CustomPaint(
                                        size: const Size(60, 60),
                                        painter: TargetReticlePainter(),
                                      ),
                                    ),

                                    // Highlight Spot Transparan (Detail visual dari gambar)
                                    Positioned(
                                      top: 75,
                                      left: 75,
                                      child: Container(
                                        width: 44,
                                        height: 32,
                                        decoration: BoxDecoration(
                                          color: const Color(
                                            0xFFEAB308,
                                          ).withValues(alpha: 0.25),
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                          border: Border.all(
                                            color: const Color(
                                              0xFFEAB308,
                                            ).withValues(alpha: 0.4),
                                          ),
                                        ),
                                        child: Align(
                                          alignment: Alignment.topRight,
                                          child: Container(
                                            width: 5,
                                            height: 5,
                                            margin: const EdgeInsets.all(4),
                                            decoration: const BoxDecoration(
                                              color: Color(0xFFEAB308),
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            // 5. Teks Instruksi Bawah Viewfinder: "Tidak perlu menata..."
                            Positioned(
                              bottom: 24,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFF231B17,
                                  ).withValues(alpha: 0.8),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.15),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.grain,
                                      color: Color(0xFFD4C8BE),
                                      size: 16,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Tidak perlu menata satu per satu biji',
                                      style: RoastmateText.bodySm.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Panel Kontrol Bawah (Bottom Controls Panel)
                      _BottomControlPanel(
                        state: cameraState,
                        onZoomChanged: (zoom) => cameraVM.setZoom(zoom),
                        onFlashToggled: () => cameraVM.toggleFlash(),
                        onShutterPressed: () => _analyzeAndOpenResult(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (_isAnalyzing) const Positioned.fill(child: AnalyzingOverlay()),
          ],
        ),
      ),
    );
  }

  /// Alur shutter: foto → inference on-device → upload Cloudinary →
  /// RPC `save_analysis` → Detail Inspeksi. RPC gagal masuk antrean offline.
  Future<void> _analyzeAndOpenResult() async {
    final cameraState = ref.read(cameraViewModelProvider);
    if (_isAnalyzing || cameraState.isLoading) return;
    final cameraVM = ref.read(cameraViewModelProvider.notifier);
    final image = await cameraVM.takePicture();
    if (!mounted) return;
    if (image == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Gagal mengambil foto. Coba lagi.')),
        );
      return;
    }

    final nameFromWidget = widget.coffeeName?.trim();
    final nameFromProvider = ref.read(scanBatchNameProvider).trim();
    final batchName = (nameFromWidget != null && nameFromWidget.isNotEmpty)
        ? nameFromWidget
        : nameFromProvider;
    final displayName = batchName.isEmpty ? 'Kopi Tanpa Nama' : batchName;

    // 1) Inference (isolate). Overlay menutup latensi; kamera dilepas dulu
    //    agar RAM lega untuk model.
    setState(() => _isAnalyzing = true);
    await cameraVM.stopPreview();
    if (!mounted) return;

    final BatchSummary summary;
    try {
      summary = await ref.read(inferencePipelineProvider).analyze(image.path);
    } on NoBeansDetectedException catch (e) {
      await _abortAnalysis(e.toString());
      return;
    } on LowQualityImageException catch (e) {
      await _abortAnalysis(e.message);
      return;
    } on InferenceException catch (e) {
      await _abortAnalysis(e.message);
      return;
    } catch (e) {
      debugPrint('[Scan] Inference gagal: $e');
      await _abortAnalysis('Analisis gagal. Coba ambil foto ulang.');
      return;
    }
    if (!mounted) return;

    final repository = ref.read(analysisRepositoryProvider);
    final queue = await ref.read(scanQueueProvider.future);
    final saveService = ScanSaveService(
      repository,
      queue,
      ref.read(scanUploadServiceProvider),
    );

    var batchLabel = '';
    try {
      batchLabel = await repository.nextBatchLabel();
    } catch (e) {
      debugPrint('[Scan] Label batch fallback: $e');
    }

    RecommendationRef? recommendation;
    final result = buildResultFromBatch(summary, displayName, batchLabel);
    try {
      recommendation = await RecommendationResolver(
        ref.read(brewingRepositoryProvider),
        const ReasonTemplateSource(),
      ).resolve(
        species: summary.species,
        roast: summary.roast,
        quality: profileName(result.qualityProfile),
      );
    } catch (e) {
      debugPrint('[Scan] Rekomendasi dilewati: $e');
    }

    // 2) Upload dulu supaya `image_path` sudah URL saat baris dibuat.
    final minimumDelay = Future<void>.delayed(const Duration(seconds: 1));
    final uploadUrl = await ref
        .read(scanUploadServiceProvider)
        .upload(image.path);
    await minimumDelay;
    if (!mounted) return;

    final uuid = const Uuid().v4();
    final payload = repository.buildSavePayload(
      result,
      createdAt: DateTime.now(),
      imagePath: uploadUrl,
      recommendation: recommendation,
      uuid: uuid,
    );

    // 3) Simpan cloud. Gagal → antrean + snackbar, hasil tetap tampil (AC-04).
    final savedId = await saveService.save(
      QueuedScan(uuid: uuid, payload: payload, localImagePath: image.path),
    );
    if (savedId == null && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Analisis akan dikirim saat koneksi kembali.'),
          ),
        );
    }
    if (!mounted) return;

    setState(() => _isAnalyzing = false);
    // Minta Detail Inspeksi membuka dialog nama batch otomatis (sekali).
    ref.read(promptBatchNameProvider.notifier).state = true;
    context.pushReplacement(
      '/result/${savedId ?? 'draft'}',
      extra: result.copyWith(imagePath: image.path, analysisId: savedId),
    );
  }

  /// Batalkan analisis: tutup overlay, beri pesan, hidupkan kamera lagi.
  Future<void> _abortAnalysis(String message) async {
    if (!mounted) return;
    setState(() => _isAnalyzing = false);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
    // Idempoten: resumePreview meng-init ulang hanya bila controller sudah
    // dilepas; initCamera punya guard anti double-init sendiri.
    await ref.read(cameraViewModelProvider.notifier).resumePreview();
  }
}

// =============================================================================
// SUB-WIDGETS & CUSTOM PAINTERS
// =============================================================================

/// Umpan Kamera Langsung (CameraPreview) dengan Fallback Gambar Placeholder
class _CameraLivePreview extends StatelessWidget {
  final CameraState state;

  const _CameraLivePreview({required this.state});

  @override
  Widget build(BuildContext context) {
    final controller = state.controller;
    final isReady =
        state.isInitialized &&
        controller != null &&
        controller.value.isInitialized;

    return Stack(
      fit: StackFit.expand,
      children: [
        if (isReady)
          // Menampilkan Umpan Uji Kamera Asli Tanpa Distorsi (Preserve Aspect Ratio)
          LayoutBuilder(
            builder: (context, constraints) {
              return ClipRect(
                child: FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox(
                    width: constraints.maxWidth,
                    height: constraints.maxWidth * controller.value.aspectRatio,
                    child: CameraPreview(controller),
                  ),
                ),
              );
            },
          )
        else
          // Fallback Gambar & Loading jika kamera belum terinisialisasi / emulator tanpa kamera
          Stack(
            fit: StackFit.expand,
            children: [
              Image.network(
                'https://images.unsplash.com/photo-1559056199-641a0ac8b55e?q=80&w=1000&auto=format&fit=crop',
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    color: const Color(0xFF2C221E),
                    child: const Center(
                      child: Icon(
                        Icons.coffee_outlined,
                        size: 80,
                        color: Color(0xFF4A3A34),
                      ),
                    ),
                  );
                },
              ),
              if (state.isLoading)
                const Center(
                  child: CircularProgressIndicator(color: Color(0xFF86EFAC)),
                ),
            ],
          ),

        // Layer Gradient Vignette di atas kamera
        AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withValues(alpha: state.isLightOn ? 0.30 : 0.60),
                Colors.black.withValues(alpha: state.isLightOn ? 0.15 : 0.50),
                Colors.black.withValues(alpha: state.isLightOn ? 0.40 : 0.70),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Tombol Circular Semi-Transparan untuk Atas Overlay
class _IconButtonCircle extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final Color iconColor;

  const _IconButtonCircle({
    required this.icon,
    required this.onTap,
    this.iconColor = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: const Color(0xFF2C231E).withValues(alpha: 0.75),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
        ),
        child: Icon(icon, color: iconColor, size: 22),
      ),
    );
  }
}

/// Panel Kontrol Bawah (Zoom, Shutter, Galeri, Flash & Catatan Kaki)
class _BottomControlPanel extends StatelessWidget {
  final CameraState state;
  final ValueChanged<String> onZoomChanged;
  final VoidCallback onFlashToggled;
  final VoidCallback onShutterPressed;

  const _BottomControlPanel({
    required this.state,
    required this.onZoomChanged,
    required this.onFlashToggled,
    required this.onShutterPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: const Color(0xFF241A16),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 1. Selector Zoom (0.5x, 1x, 2x)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildZoomOption('0.5x'),
              const SizedBox(width: 16),
              _buildZoomOption('1x'),
              const SizedBox(width: 16),
              _buildZoomOption('2x'),
            ],
          ),

          const SizedBox(height: 20),

          // 2. Baris Tombol Aksi (Galeri, Shutter, Flash)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Tombol Galeri
              _buildActionButton(
                icon: Icons.photo_library_outlined,
                label: 'Galeri',
                onTap: () {},
              ),

              // Tombol Shutter Bulat Besar
              GestureDetector(
                key: const Key('scan_shutter_button'),
                onTap: state.isTakingPicture ? null : onShutterPressed,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    border: Border.all(
                      color: const Color(0xFF4A342B),
                      width: 4,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.3),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Center(
                    child: state.isTakingPicture
                        ? const SizedBox(
                            width: 28,
                            height: 28,
                            child: CircularProgressIndicator(
                              color: Color(0xFF5A382C),
                              strokeWidth: 3,
                            ),
                          )
                        : Container(
                            width: 58,
                            height: 58,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFFE5DDD5),
                                width: 2,
                              ),
                            ),
                          ),
                  ),
                ),
              ),

              // Tombol Flash (Mati / Nyala)
              _buildActionButton(
                icon: state.isFlashOn ? Icons.flash_on : Icons.flash_off,
                label: state.isFlashOn ? 'Nyala' : 'Mati',
                onTap: onFlashToggled,
              ),
            ],
          ),

          const SizedBox(height: 20),

          // 3. Catatan Kaki Paling Bawah
          Text(
            'Roastmate hanya menilai biji yang terlihat pada permukaan foto.',
            textAlign: TextAlign.center,
            style: RoastmateText.bodySm.copyWith(
              color: const Color(0xFFB8ACA0),
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildZoomOption(String zoomText) {
    final isSelected = state.selectedZoom == zoomText;
    return GestureDetector(
      onTap: () => onZoomChanged(zoomText),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: isSelected ? 44 : 38,
        height: isSelected ? 44 : 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFF7F4EE) : Colors.transparent,
          shape: BoxShape.circle,
        ),
        child: Text(
          zoomText,
          style: RoastmateText.titleSm.copyWith(
            color: isSelected ? const Color(0xFF1E1613) : Colors.white70,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: const Color(0xFF382A23).withValues(alpha: 0.8),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
            ),
            child: Icon(icon, color: Colors.white, size: 22),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: RoastmateText.bodySm.copyWith(
              color: Colors.white70,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// CUSTOM PAINTERS UNTUK OVERLAY VIEWFINDER
// =============================================================================

/// Custom Painter untuk Menggambar 4 Siku Putih di Sudut Area Pemindaian
class ViewfinderCornerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 3.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    const cornerLength = 28.0;

    // Top-Left Corner ┌
    final topLeftPath = Path()
      ..moveTo(0, cornerLength)
      ..lineTo(0, 0)
      ..lineTo(cornerLength, 0);
    canvas.drawPath(topLeftPath, paint);

    // Top-Right Corner ┐
    final topRightPath = Path()
      ..moveTo(size.width - cornerLength, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, cornerLength);
    canvas.drawPath(topRightPath, paint);

    // Bottom-Left Corner └
    final bottomLeftPath = Path()
      ..moveTo(0, size.height - cornerLength)
      ..lineTo(0, size.height)
      ..lineTo(cornerLength, size.height);
    canvas.drawPath(bottomLeftPath, paint);

    // Bottom-Right Corner ┘
    final bottomRightPath = Path()
      ..moveTo(size.width - cornerLength, size.height)
      ..lineTo(size.width, size.height)
      ..lineTo(size.width, size.height - cornerLength);
    canvas.drawPath(bottomRightPath, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Custom Painter untuk Menggambar Dotted Target Circle dengan Titik Putih di Tengah
class TargetReticlePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    final dashPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.85)
      ..strokeWidth = 1.8
      ..style = PaintingStyle.stroke;

    // Menggambar lingkaran putus-putus (Dashed Circle)
    const int dashCount = 20;
    const double dashAngle = (2 * math.pi) / dashCount;
    for (int i = 0; i < dashCount; i += 2) {
      final startAngle = i * dashAngle;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        dashAngle,
        false,
        dashPaint,
      );
    }

    // Menggambar Titik Putih di Tengah Target Circle
    final centerDotPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    canvas.drawCircle(center, 3.0, centerDotPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
