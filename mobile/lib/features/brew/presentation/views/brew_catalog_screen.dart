import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/roastmate_colors.dart';
import '../../../../core/theme/roastmate_radius.dart';
import '../../../../core/theme/roastmate_spacing.dart';
import '../../../../core/theme/roastmate_text.dart';
import '../../../../core/widgets/roastmate_app_header.dart';
import '../viewmodels/brew_view_model.dart';
import '../widgets/brew_filter_bar.dart';
import '../widgets/brew_method_card.dart';
import '../widgets/brewing_tip_card.dart';
import '../widgets/user_recipe_card.dart';

/// Layar "Resep Seduh" — katalog metode seduh (FR-06).
class BrewCatalogScreen extends ConsumerWidget {
  const BrewCatalogScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(brewCatalogProvider);

    return Scaffold(
      backgroundColor: RoastmateColors.background,
      appBar: RoastmateAppHeader(
        subtitle: 'Seduh',
        onSettings: () => context.push('/profile'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildTitleRow(context, state),
            const SizedBox(height: RoastmateSpacing.lg),
            BrewFilterBar(
              ownership: state.ownership,
              speciesFilter: state.speciesFilter,
              roastFilter: state.roastFilter,
              onOwnership: (value) =>
                  ref.read(brewCatalogProvider.notifier).setOwnership(value),
              onSpecies: (value) =>
                  ref.read(brewCatalogProvider.notifier).setSpeciesFilter(value),
              onRoast: (value) =>
                  ref.read(brewCatalogProvider.notifier).setRoastFilter(value),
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
              Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: RoastmateSpacing.xl,
                ),
                child: Center(
                  child: Column(
                    children: [
                      Text(
                        state.errorMessage!,
                        style: RoastmateText.bodyMd.copyWith(
                          color: RoastmateColors.error,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: RoastmateSpacing.md),
                      OutlinedButton(
                        onPressed: () =>
                            ref.read(brewCatalogProvider.notifier).load(),
                        child: const Text('Coba Lagi'),
                      ),
                    ],
                  ),
                ),
              )
            else if (state.isEmpty || state.isFilterEmpty)
              state.isFilterEmpty && state.hasActiveFilters
                  ? _buildFilterEmpty(context, ref)
                  : _buildEmpty(context)
            else ...[
              if (state.filteredMethods.isNotEmpty) ...[
                for (final method in state.filteredMethods)
                  Padding(
                    padding: const EdgeInsets.only(bottom: RoastmateSpacing.lg),
                    child: BrewMethodCard(
                      method: method,
                      recipe: state.recipeForMethod(method.methodId),
                      onStartSetup: () =>
                          _openDetail(context, method.methodId),
                    ),
                  ),
              ],
              const SizedBox(height: RoastmateSpacing.sm),
              if (state.ownership != 'mine') ...[
                _buildUserRecipesHeader(state),
                const SizedBox(height: RoastmateSpacing.sm),
                if (state.userRecipes.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: RoastmateSpacing.sm,
                    ),
                    child: Text(
                      'Belum ada resep buatanmu — ketuk tombol + di pojok '
                      'kanan bawah untuk menambah.',
                      style: RoastmateText.bodySm.copyWith(
                        color: RoastmateColors.textSecondary,
                      ),
                    ),
                  )
                else
                  for (final recipe in state.filteredUserRecipes)
                    Padding(
                      padding:
                          const EdgeInsets.only(bottom: RoastmateSpacing.sm),
                      child: UserRecipeCard(
                        recipe: recipe,
                        method: recipe.methodId == null
                            ? null
                            : state.methodById(recipe.methodId!),
                        onTap: () =>
                            context.push('/brewing/user/${recipe.recipeId}'),
                      ),
                    ),
              ],
            ],
            const SizedBox(height: RoastmateSpacing.sm),
            const BrewingTipCard(),
            const SizedBox(height: RoastmateSpacing.xl),
          ],
        ),
      ),
    );
  }

  void _openDetail(BuildContext context, String methodId) {
    context.push('/brewing/$methodId');
  }

  Widget _buildUserRecipesHeader(BrewCatalogState state) {
    return Row(
      children: [
        Text(
          'Resep Kamu',
          style: RoastmateText.titleMd.copyWith(
            color: RoastmateColors.textPrimary,
          ),
        ),
        const SizedBox(width: RoastmateSpacing.xs),
        Text(
          '${state.userRecipes.length}',
          style: RoastmateText.bodySm.copyWith(
            color: RoastmateColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildTitleRow(BuildContext context, BrewCatalogState state) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Katalog Metode Seduh',
                style: RoastmateText.titleLg.copyWith(
                  color: RoastmateColors.textPrimary,
                ),
              ),
              const SizedBox(height: RoastmateSpacing.xs),
              Text(
                '${state.methods.length} Metode Inti Tersedia',
                style: RoastmateText.bodySm.copyWith(
                  color: RoastmateColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: RoastmateSpacing.md),
        InkWell(
          borderRadius: BorderRadius.circular(RoastmateRadius.full),
          onTap: () => context.push('/brewing/new'),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: RoastmateSpacing.md,
              vertical: RoastmateSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: RoastmateColors.surfaceContainer,
              borderRadius: BorderRadius.circular(RoastmateRadius.full),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.tune,
                  size: 16,
                  color: RoastmateColors.textSecondary,
                ),
                const SizedBox(width: RoastmateSpacing.xs),
                Text(
                  'Kustomisasi',
                  style: RoastmateText.labelMd.copyWith(
                    color: RoastmateColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Empty state kombinasi filter tanpa hasil (F11) + tombol reset.
  Widget _buildFilterEmpty(BuildContext context, WidgetRef ref) {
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
            'Tidak ada resep dengan filter ini',
            style: RoastmateText.bodyLg.copyWith(
              color: RoastmateColors.textPrimary,
            ),
          ),
          const SizedBox(height: RoastmateSpacing.md),
          OutlinedButton(
            onPressed: () =>
                ref.read(brewCatalogProvider.notifier).resetFilters(),
            child: const Text('Reset filter'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty(BuildContext context) {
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
            Icons.coffee_outlined,
            size: 32,
            color: RoastmateColors.iconMuted,
          ),
          const SizedBox(height: RoastmateSpacing.md),
          Text(
            'Belum ada metode seduh tersedia.',
            style: RoastmateText.bodyLg.copyWith(
              color: RoastmateColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
