import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/roastmate_colors.dart';
import '../../../../core/theme/roastmate_radius.dart';
import '../../../../core/theme/roastmate_spacing.dart';
import '../../../../core/theme/roastmate_text.dart';
import '../../../../core/widgets/roastmate_app_header.dart';
import '../../domain/entities/brew_recipe.dart';
import '../viewmodels/brew_view_model.dart';
import '../widgets/recommendation_rule_card.dart';

/// Halaman "Panduan" — daftar 20 kombinasi resep KB
/// (jenis biji × roast × kualitas → metode seduh) + referensi sumber.
class RecommendationGuideScreen extends ConsumerStatefulWidget {
  const RecommendationGuideScreen({super.key});

  @override
  ConsumerState<RecommendationGuideScreen> createState() =>
      _RecommendationGuideScreenState();
}

class _GuideEntry {
  final BrewMethod method;
  final BrewRecipe recipe;

  const _GuideEntry({required this.method, required this.recipe});
}

class _RecommendationGuideScreenState
    extends ConsumerState<RecommendationGuideScreen> {
  static const List<String> _speciesOptions = [
    'Arabica',
    'Robusta',
    'Liberika',
    'Mixed',
  ];
  static const List<String> _roastOptions = ['Light', 'Medium', 'Dark'];
  static const List<String> _qualityOptions = ['High', 'Medium', 'Low'];

  String? _species;
  String? _roast;
  String? _quality;

  bool get _hasFilter =>
      _species != null || _roast != null || _quality != null;

  List<_GuideEntry> _buildEntries(BrewCatalogState state) {
    final entries = <_GuideEntry>[];
    for (final recipe in state.recipes) {
      final methodId = recipe.methodId;
      if (methodId == null) continue;
      final method = state.methodById(methodId);
      if (method == null) continue;
      entries.add(_GuideEntry(method: method, recipe: recipe));
    }
    entries.sort((a, b) {
      final bySpecies = _speciesRank(
        a.recipe.species,
      ).compareTo(_speciesRank(b.recipe.species));
      if (bySpecies != 0) return bySpecies;
      final byRoast = _roastRank(
        a.recipe.roastContext,
      ).compareTo(_roastRank(b.recipe.roastContext));
      if (byRoast != 0) return byRoast;
      final byQuality = _qualityRank(
        a.recipe.qualityProfile,
      ).compareTo(_qualityRank(b.recipe.qualityProfile));
      if (byQuality != 0) return byQuality;
      return a.recipe.recipeId.compareTo(b.recipe.recipeId);
    });
    return entries;
  }

  int _speciesRank(String species) {
    final index = _speciesOptions.indexOf(species);
    return index < 0 ? _speciesOptions.length : index;
  }

  int _roastRank(String roastContext) {
    final parts = roastContext.split('/').map((p) => p.trim());
    var best = _roastOptions.length;
    for (final part in parts) {
      final index = _roastOptions.indexOf(part);
      if (index >= 0 && index < best) best = index;
    }
    return best;
  }

  int _qualityRank(String quality) {
    final index = _qualityOptions.indexOf(quality);
    return index < 0 ? _qualityOptions.length : index;
  }

  bool _matchesFilters(BrewRecipe recipe) {
    if (_species != null && recipe.species != _species) return false;
    if (_roast != null) {
      final contexts = recipe.roastContext.split('/');
      if (!contexts.any((c) => c.trim() == _roast)) return false;
    }
    if (_quality != null && recipe.qualityProfile != _quality) return false;
    return true;
  }

  void _resetFilters() {
    setState(() {
      _species = null;
      _roast = null;
      _quality = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(brewCatalogProvider);
    final entries = _buildEntries(state);
    final filtered = entries
        .where((entry) => _matchesFilters(entry.recipe))
        .toList();

    return Scaffold(
      backgroundColor: RoastmateColors.background,
      appBar: RoastmateAppHeader(
        subtitle: 'Panduan',
        onSettings: () => context.push('/profile'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Panduan Rekomendasi Seduh',
              style: RoastmateText.titleLg.copyWith(
                color: RoastmateColors.textPrimary,
              ),
            ),
            const SizedBox(height: RoastmateSpacing.xs),
            Text(
              'Kombinasi biji, roast, dan kualitas → metode seduh dari '
              'knowledge base.',
              style: RoastmateText.bodySm.copyWith(
                color: RoastmateColors.textSecondary,
              ),
            ),
            if (!state.isLoading && state.errorMessage == null) ...[
              const SizedBox(height: RoastmateSpacing.xs),
              Text(
                '${filtered.length} dari ${entries.length} kombinasi',
                style: RoastmateText.labelSm.copyWith(
                  color: RoastmateColors.textSecondary,
                ),
              ),
            ],
            const SizedBox(height: RoastmateSpacing.md),
            _buildFilterGroup(
              groupKey: 'species',
              label: 'JENIS BIJI',
              options: _speciesOptions,
              selected: _species,
              onChanged: (value) => setState(() => _species = value),
            ),
            const SizedBox(height: RoastmateSpacing.sm),
            _buildFilterGroup(
              groupKey: 'roast',
              label: 'ROAST',
              options: _roastOptions,
              selected: _roast,
              onChanged: (value) => setState(() => _roast = value),
            ),
            const SizedBox(height: RoastmateSpacing.sm),
            _buildFilterGroup(
              groupKey: 'quality',
              label: 'KUALITAS',
              options: _qualityOptions,
              selected: _quality,
              onChanged: (value) => setState(() => _quality = value),
            ),
            const SizedBox(height: RoastmateSpacing.lg),
            if (state.isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: RoastmateSpacing.xl),
                child: Center(
                  child: CircularProgressIndicator(
                    color: RoastmateColors.primary,
                  ),
                ),
              )
            else if (state.errorMessage != null)
              _buildError(state.errorMessage!)
            else if (entries.isEmpty)
              _buildEmpty('Belum ada kombinasi resep tersedia.')
            else if (filtered.isEmpty)
              _buildFilterEmpty()
            else
              for (final entry in filtered)
                Padding(
                  padding: const EdgeInsets.only(bottom: RoastmateSpacing.lg),
                  child: RecommendationRuleCard(
                    method: entry.method,
                    recipe: entry.recipe,
                    onTap: () => context.push('/brewing/${entry.method.methodId}'),
                  ),
                ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterGroup({
    required String groupKey,
    required String label,
    required List<String> options,
    required String? selected,
    required ValueChanged<String?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: RoastmateText.labelSm.copyWith(
            color: RoastmateColors.textSecondary,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: RoastmateSpacing.xs),
        Wrap(
          spacing: RoastmateSpacing.sm,
          runSpacing: RoastmateSpacing.xs,
          children: [
            for (final option in options)
              FilterChip(
                key: ValueKey('guide_filter_${groupKey}_$option'),
                label: Text(option),
                selected: selected == option,
                onSelected: (_) => onChanged(selected == option ? null : option),
                selectedColor: RoastmateColors.terracottaSoft,
                checkmarkColor: RoastmateColors.primary,
                labelStyle: RoastmateText.labelMd.copyWith(
                  color: selected == option
                      ? RoastmateColors.primary
                      : RoastmateColors.textSecondary,
                ),
                showCheckmark: false,
                side: BorderSide(
                  color: selected == option
                      ? RoastmateColors.primary
                      : RoastmateColors.borderDefault,
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildError(String message) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: RoastmateSpacing.xl),
      child: Center(
        child: Column(
          children: [
            Text(
              message,
              style: RoastmateText.bodyMd.copyWith(
                color: RoastmateColors.error,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: RoastmateSpacing.md),
            OutlinedButton(
              onPressed: () => ref.read(brewCatalogProvider.notifier).load(),
              child: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterEmpty() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(RoastmateSpacing.xl),
      decoration: BoxDecoration(
        color: RoastmateColors.surface,
        borderRadius: BorderRadius.circular(RoastmateRadius.large),
        border: Border.all(color: RoastmateColors.borderDefault),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.filter_alt_off_outlined,
            size: 32,
            color: RoastmateColors.iconMuted,
          ),
          const SizedBox(height: RoastmateSpacing.md),
          Text(
            'Tidak ada kombinasi dengan filter ini',
            style: RoastmateText.bodyLg.copyWith(
              color: RoastmateColors.textPrimary,
            ),
            textAlign: TextAlign.center,
          ),
          if (_hasFilter) ...[
            const SizedBox(height: RoastmateSpacing.md),
            OutlinedButton(
              onPressed: _resetFilters,
              child: const Text('Reset filter'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEmpty(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(RoastmateSpacing.xl),
      decoration: BoxDecoration(
        color: RoastmateColors.surface,
        borderRadius: BorderRadius.circular(RoastmateRadius.large),
        border: Border.all(color: RoastmateColors.borderDefault),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.menu_book_outlined,
            size: 32,
            color: RoastmateColors.iconMuted,
          ),
          const SizedBox(height: RoastmateSpacing.md),
          Text(
            message,
            style: RoastmateText.bodyLg.copyWith(
              color: RoastmateColors.textPrimary,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
