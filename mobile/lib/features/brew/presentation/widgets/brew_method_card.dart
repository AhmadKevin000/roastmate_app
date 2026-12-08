import 'package:flutter/material.dart';

import '../../../../core/theme/roastmate_colors.dart';
import '../../../../core/theme/roastmate_radius.dart';
import '../../../../core/theme/roastmate_spacing.dart';
import '../../../../core/theme/roastmate_text.dart';
import '../../domain/entities/brew_recipe.dart';
import 'brew_metric_tile.dart';
import 'species_badge.dart';

/// Kartu metode pada Katalog Seduh (layar "Resep Seduh").
class BrewMethodCard extends StatelessWidget {
  final BrewMethod method;
  final BrewRecipe? recipe;
  final List<String> supportedSpecies;
  final bool highlightActiveSpecies;
  final VoidCallback onStartSetup;

  const BrewMethodCard({
    super.key,
    required this.method,
    required this.recipe,
    this.supportedSpecies = const [],
    this.highlightActiveSpecies = false,
    required this.onStartSetup,
  });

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
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: RoastmateColors.espressoSoft,
                  borderRadius: BorderRadius.circular(RoastmateRadius.medium),
                ),
                clipBehavior: Clip.antiAlias,
                child: method.imageAsset != null && method.imageAsset!.isNotEmpty
                    ? Image.asset(
                        method.imageAsset!,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => const Icon(
                          Icons.coffee_maker_outlined,
                          color: RoastmateColors.primary,
                        ),
                      )
                    : const Icon(
                        Icons.coffee_maker_outlined,
                        color: RoastmateColors.primary,
                      ),
              ),
              const SizedBox(width: RoastmateSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      method.methodName,
                      style: RoastmateText.titleLg.copyWith(
                        color: RoastmateColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      method.subtitle,
                      style: RoastmateText.bodySm.copyWith(
                        color: RoastmateColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: RoastmateSpacing.md),
          if (supportedSpecies.isNotEmpty || recipe != null) ...[
            Wrap(
              spacing: RoastmateSpacing.xs,
              runSpacing: RoastmateSpacing.xs,
              children: [
                if (supportedSpecies.isNotEmpty)
                  for (final species in supportedSpecies)
                    SpeciesBadge(
                      species: species,
                      highlighted:
                          highlightActiveSpecies && recipe?.species == species,
                    )
                else if (recipe != null)
                  SpeciesBadge(
                    species: recipe!.species,
                    highlighted: highlightActiveSpecies,
                  ),
                if (recipe != null && recipe!.roastContext.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: RoastmateSpacing.sm,
                      vertical: RoastmateSpacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color: RoastmateColors.surfaceContainer,
                      borderRadius: BorderRadius.circular(RoastmateRadius.full),
                    ),
                    child: Text(
                      recipe!.roastContext,
                      style: RoastmateText.labelSm.copyWith(
                        color: RoastmateColors.textSecondary,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: RoastmateSpacing.md),
          ],
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(RoastmateSpacing.md),
            decoration: BoxDecoration(
              color: RoastmateColors.surfaceContainer,
              borderRadius: BorderRadius.circular(RoastmateRadius.small),
            ),
            child: Text(
              '“${method.description}”',
              style: RoastmateText.bodyMd.copyWith(
                color: RoastmateColors.textSecondary,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
          const SizedBox(height: RoastmateSpacing.md),
          Row(
            children: [
              Expanded(
                child: BrewMetricTile(
                  icon: Icons.scale_outlined,
                  label: 'Rasio',
                  value: recipe?.ratioLabel ?? '—',
                ),
              ),
              const SizedBox(width: RoastmateSpacing.md),
              Expanded(
                child: BrewMetricTile(
                  icon: Icons.timer_outlined,
                  label: 'Waktu',
                  value: recipe?.timeLabel ?? '—',
                ),
              ),
            ],
          ),
          const SizedBox(height: RoastmateSpacing.md),
          Row(
            children: [
              Expanded(
                child: BrewMetricTile(
                  icon: Icons.grain,
                  label: 'Grind',
                  value: recipe?.grindLabel ?? '—',
                ),
              ),
              const SizedBox(width: RoastmateSpacing.md),
              Expanded(
                child: BrewMetricTile(
                  icon: Icons.thermostat_outlined,
                  label: 'Suhu',
                  value: recipe?.tempLabel ?? '—',
                ),
              ),
            ],
          ),
          const SizedBox(height: RoastmateSpacing.lg),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: onStartSetup,
              icon: const Icon(Icons.tune, size: 18),
              label: Text('Mulai Setup', style: RoastmateText.labelLg),
              style: ElevatedButton.styleFrom(
                backgroundColor: RoastmateColors.terracottaSoft,
                foregroundColor: RoastmateColors.primary,
                elevation: 0,
                minimumSize: const Size(0, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(RoastmateRadius.small),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
