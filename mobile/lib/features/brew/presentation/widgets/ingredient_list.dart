import 'package:flutter/material.dart';

import '../../../../core/theme/roastmate_colors.dart';
import '../../../../core/theme/roastmate_radius.dart';
import '../../../../core/theme/roastmate_spacing.dart';
import '../../../../core/theme/roastmate_text.dart';
import '../../domain/entities/brew_recipe.dart';

/// Bagian "Bahan Tambahan" pada Detail Resep user (C).
///
/// Hanya dirender bila resep punya bahan — resep KB tidak memakai section ini.
class IngredientList extends StatelessWidget {
  final List<RecipeIngredient> ingredients;

  const IngredientList({super.key, required this.ingredients});

  @override
  Widget build(BuildContext context) {
    return Container(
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
                Icons.local_cafe_outlined,
                size: 18,
                color: RoastmateColors.textSecondary,
              ),
              const SizedBox(width: RoastmateSpacing.sm),
              Text(
                'Bahan Tambahan',
                style: RoastmateText.titleMd.copyWith(
                  color: RoastmateColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: RoastmateSpacing.md),
          for (var i = 0; i < ingredients.length; i++)
            _IngredientItem(
              ingredient: ingredients[i],
              isLast: i == ingredients.length - 1,
            ),
        ],
      ),
    );
  }
}

class _IngredientItem extends StatelessWidget {
  final RecipeIngredient ingredient;
  final bool isLast;

  const _IngredientItem({required this.ingredient, required this.isLast});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: isLast ? 0 : RoastmateSpacing.sm,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Icon(
              Icons.circle,
              size: 6,
              color: RoastmateColors.primary,
            ),
          ),
          const SizedBox(width: RoastmateSpacing.sm),
          Expanded(
            child: Text(
              ingredient.label,
              style: RoastmateText.bodyMd.copyWith(
                color: RoastmateColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}