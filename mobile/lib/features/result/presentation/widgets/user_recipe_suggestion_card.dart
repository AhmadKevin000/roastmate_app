import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/roastmate_colors.dart';
import '../../../../core/theme/roastmate_radius.dart';
import '../../../../core/theme/roastmate_spacing.dart';
import '../../../../core/theme/roastmate_text.dart';
import '../../../../shared/models/analysis_result.dart';
import '../../../brew/domain/entities/brew_recipe.dart';
import '../../../brew/presentation/viewmodels/brew_view_model.dart';

/// Kartu "Resep kamu juga cocok" pada Detail Inspeksi (D-A).
///
/// Terpisah dari rekomendasi KB: hanya menampilkan resep buatan user dengan
/// species yang sama (roast yang persis cocok diurutkan lebih dulu).
/// Tanpa resep cocok / gagal muat → kartu tidak dirender, halaman hasil
/// tidak terganggu.
class UserRecipeSuggestionCard extends ConsumerWidget {
  final InspectionResult result;

  const UserRecipeSuggestionCard({super.key, required this.result});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (result.species.isEmpty) return const SizedBox.shrink();

    final suggestions = ref.watch(
      userRecipeSuggestionsProvider((
        species: result.species,
        roast: result.roast,
      )),
    );
    final recipes = suggestions.valueOrNull;
    if (recipes == null || recipes.isEmpty) return const SizedBox.shrink();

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
                Icons.bookmark_outline,
                size: 18,
                color: RoastmateColors.textSecondary,
              ),
              const SizedBox(width: RoastmateSpacing.sm),
              Expanded(
                child: Text(
                  'Resep kamu juga cocok',
                  style: RoastmateText.titleMd.copyWith(
                    color: RoastmateColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: RoastmateSpacing.sm),
          for (var i = 0; i < recipes.length; i++) ...[
            _SuggestionItem(recipe: recipes[i]),
            if (i < recipes.length - 1) const Divider(height: 1),
          ],
        ],
      ),
    );
  }
}

class _SuggestionItem extends StatelessWidget {
  final BrewRecipe recipe;

  const _SuggestionItem({required this.recipe});

  @override
  Widget build(BuildContext context) {
    final methodName = recipe.methodName.isEmpty
        ? 'Resep kamu'
        : recipe.methodName;
    final subtitle = [
      methodName,
      recipe.roastContext,
      if (recipe.ratioLabel != '—') recipe.ratioLabel,
    ].join(' · ');

    return InkWell(
      onTap: () => context.push('/brewing/user/${recipe.recipeId}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: RoastmateSpacing.md),
        child: Row(
          children: [
            const Icon(
              Icons.local_cafe_outlined,
              size: 18,
              color: RoastmateColors.primary,
            ),
            const SizedBox(width: RoastmateSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    recipe.name.isEmpty ? 'Resep tanpa nama' : recipe.name,
                    style: RoastmateText.bodyMd.copyWith(
                      color: RoastmateColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: RoastmateSpacing.xs),
                  Text(
                    subtitle,
                    style: RoastmateText.bodySm.copyWith(
                      color: RoastmateColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right,
              size: 18,
              color: RoastmateColors.iconMuted,
            ),
          ],
        ),
      ),
    );
  }
}