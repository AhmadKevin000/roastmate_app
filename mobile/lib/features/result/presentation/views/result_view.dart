import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/roastmate_colors.dart';
import '../../../../core/theme/roastmate_text.dart';
import '../../../../core/theme/roastmate_spacing.dart';
import '../../../../core/theme/roastmate_radius.dart';
import '../../../../shared/models/analysis_result.dart';
import '../../../analysis/data/sources/analysis_cloud_repository.dart';
import '../viewmodels/result_view_model.dart';
import '../widgets/inspection_header.dart';
import '../widgets/quality_score_card.dart';
import '../widgets/brew_recommendation_card.dart';
import '../widgets/user_recipe_suggestion_card.dart';
import '../widgets/personal_rating_card.dart';
import '../widgets/visual_evidence_card.dart';
import '../widgets/disclaimer_banner.dart';
import '../../../../core/widgets/roastmate_app_bar.dart';
import '../../../scan/presentation/viewmodels/scan_setup_view_model.dart';

/// Layar Detail Inspeksi: data dibaca **dari Supabase per [analysisId]**,
/// bukan dari `state.extra`.
///
/// [fallback] dipakai saat [analysisId] null (route `draft` setelah scan)
/// atau baca cloud gagal — data in-memory alur scan tetap tampil (AC-04).
class InspectionDetailScreen extends ConsumerStatefulWidget {
  /// UUID baris `analyses`; null bila belum tersimpan di cloud.
  final String? analysisId;

  /// Data in-memory cadangan (route extra, alur scan).
  final InspectionResult? fallback;

  const InspectionDetailScreen({super.key, this.analysisId, this.fallback});

  @override
  ConsumerState<InspectionDetailScreen> createState() =>
      _InspectionDetailScreenState();
}

class _InspectionDetailScreenState
    extends ConsumerState<InspectionDetailScreen> {
  late final ResultViewModel _viewModel;
  late final VoidCallback _removeListener;
  bool _autoPromptDone = false;

  @override
  void initState() {
    super.initState();
    _viewModel = ResultViewModel(
      analysisId: widget.analysisId,
      fallback: widget.fallback,
      repository: ref.read(analysisRepositoryProvider),
    );
    _removeListener = _viewModel.addListener((_) {
      if (mounted) setState(() {});
    }, fireImmediately: false);
    _viewModel.load();
  }

  @override
  void dispose() {
    _removeListener();
    _viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Alur scan baru → tawarkan nama batch otomatis sekali, setelah data
    // tampil. Dialog hanya terbuka bila flag di-set (bukan dari riwayat).
    if (!_autoPromptDone && _viewModel.viewState.content != null) {
      _autoPromptDone = true;
      final shouldPrompt = ref.read(promptBatchNameProvider.notifier).state;
      if (shouldPrompt) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          ref.read(promptBatchNameProvider.notifier).state = false;
          _editBatchName(
            _viewModel.viewState.content?.displayResult.batchName ?? '',
          );
        });
      }
    }
    return Scaffold(
      backgroundColor: RoastmateColors.background,
      appBar: const RoastmateAppBar(title: 'Detail Inspeksi'),
      body: _buildBody(),
    );
  }

  /// Dialog ubah nama batch. Berhasil → nama ikut tersimpan di cloud.
  Future<void> _editBatchName(String current) async {
    final controller = TextEditingController(text: current);
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: RoastmateColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(RoastmateRadius.medium),
        ),
        title: Text('Ubah Nama Batch', style: RoastmateText.titleMd),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 60,
          decoration: const InputDecoration(
            hintText: 'Contoh: Arabica Gayo',
            counterText: '',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text('Batal', style: RoastmateText.labelMd),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: RoastmateColors.primary,
              foregroundColor: RoastmateColors.surface,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text('Simpan', style: RoastmateText.labelMd),
          ),
        ],
      ),
    );
    if (saved != true || !mounted) return;
    final ok = await _viewModel.renameBatch(controller.text);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok ? 'Nama batch diperbarui' : 'Gagal menyimpan nama. Coba lagi.',
        ),
      ),
    );
  }

  Widget _buildBody() {
    final state = _viewModel.viewState;

    if (state.loading) {
      return const Center(
        child: CircularProgressIndicator(color: RoastmateColors.primary),
      );
    }

    if (state.error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(state.error!, style: RoastmateText.bodyLg),
            const SizedBox(height: RoastmateSpacing.md),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: RoastmateColors.primary,
                foregroundColor: RoastmateColors.surface,
              ),
              onPressed: () => _viewModel.load(),
              child: const Text("Coba lagi"),
            ),
          ],
        ),
      );
    }

    final detail = state.content!;
    final result = detail.displayResult;

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 840),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: constraints.maxWidth >= 600
                      ? (constraints.maxWidth > 720
                            ? (constraints.maxWidth - 720) / 2
                            : 0)
                      : 0,
                ),
                child: Column(
                  children: [
                    const SizedBox(height: RoastmateSpacing.lg),
                    InspectionHeader(
                      batchLabel: result.batchLabel,
                      batchName: result.batchName,
                      analyzedAgo: result.analyzedAgo,
                      onEditName: () => _editBatchName(result.batchName),
                    ),
                    const SizedBox(height: RoastmateSpacing.xl),
                    QualityScoreCard(result: result),
                    const SizedBox(height: RoastmateSpacing.xl),
                    if (result.roast.toLowerCase() != 'green' &&
                        result.recommendation != null)
                      BrewRecommendationCard(result: result),
                    if (result.roast.toLowerCase() == 'green' ||
                        result.recommendation == null)
                      Container(
                        margin: const EdgeInsets.symmetric(
                          horizontal: RoastmateSpacing.lg,
                        ),
                        padding: const EdgeInsets.all(RoastmateSpacing.lg),
                        decoration: BoxDecoration(
                          color: RoastmateColors.statusInfoContainer,
                          borderRadius: BorderRadius.circular(
                            RoastmateRadius.large,
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.info,
                              color: RoastmateColors.statusInfo,
                            ),
                            const SizedBox(width: RoastmateSpacing.md),
                            Expanded(
                              child: Text(
                                "Biji masih Green — perlu roasting, tanpa parameter seduh.",
                                style: RoastmateText.bodyLg.copyWith(
                                  color: RoastmateColors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (result.roast.toLowerCase() != 'green') ...[
                      const SizedBox(height: RoastmateSpacing.xl),
                      UserRecipeSuggestionCard(result: result),
                    ],
                    const SizedBox(height: RoastmateSpacing.xl),
                    _SummaryCard(text: detail.summaryText),
                    const SizedBox(height: RoastmateSpacing.xl),
                    PersonalRatingCard(
                      ratingKey: result.batchLabel,
                      analysisId: widget.analysisId ?? detail.analysisId,
                      initialStars: detail.personalRating,
                      initialNote: detail.personalRatingNote,
                    ),
                    const SizedBox(height: RoastmateSpacing.xl),
                    VisualEvidenceCard(
                      result: result,
                      imagePath: detail.imagePath,
                    ),
                    const SizedBox(height: RoastmateSpacing.xl),
                    const DisclaimerBanner(),
                    const SizedBox(height: RoastmateSpacing.xl),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Kartu ringkasan analisis — `summaryText` di-generate saat baca dari DB
/// (D-20), jadi di-render di layar, bukan disimpan.
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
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
            children: [
              const Icon(
                Icons.summarize_outlined,
                size: 16,
                color: RoastmateColors.textSecondary,
              ),
              const SizedBox(width: RoastmateSpacing.sm),
              Text(
                "RINGKASAN ANALISIS",
                style: RoastmateText.labelSm.copyWith(
                  color: RoastmateColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: RoastmateSpacing.md),
          Text(
            text,
            style: RoastmateText.bodyLg.copyWith(
              color: RoastmateColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
