import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/theme/roastmate_colors.dart';
import '../../../../core/theme/roastmate_radius.dart';
import '../../../../core/theme/roastmate_spacing.dart';
import '../../../../core/theme/roastmate_text.dart';
import '../../data/sources/brew_source_registry.dart';
import '../../domain/entities/brew_recipe.dart';
import 'brew_metric_tile.dart';
import 'species_badge.dart';

/// Kartu satu kombinasi resep KB di halaman Panduan:
/// jenis biji × roast × kualitas → metode seduh + referensi sumber.
class RecommendationRuleCard extends StatelessWidget {
  final BrewMethod method;
  final BrewRecipe recipe;
  final VoidCallback onTap;

  const RecommendationRuleCard({
    super.key,
    required this.method,
    required this.recipe,
    required this.onTap,
  });

  Future<void> _openSource(BuildContext context, BrewSourceReference ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final uri = Uri.tryParse(ref.url.trim());
    if (uri == null ||
        !uri.hasAuthority ||
        (uri.scheme != 'http' && uri.scheme != 'https')) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Tautan referensi tidak valid')),
      );
      return;
    }
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok) {
        messenger.showSnackBar(
          SnackBar(content: Text('Gagal membuka tautan: $uri')),
        );
      }
    } on Exception {
      messenger.showSnackBar(
        SnackBar(content: Text('Gagal membuka tautan: $uri')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final source = brewSourceFor(recipe.source);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: ValueKey('guide_card_${recipe.recipeId}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(RoastmateRadius.large),
        child: Container(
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
                  Expanded(
                    child: Wrap(
                      spacing: RoastmateSpacing.xs,
                      runSpacing: RoastmateSpacing.xs,
                      children: [
                        SpeciesBadge(species: recipe.species),
                        _badge(
                          recipe.roastContext,
                          background: RoastmateColors.surfaceContainer,
                          foreground: RoastmateColors.textSecondary,
                        ),
                        _badge(
                          'Kualitas ${recipe.qualityProfile}',
                          background: RoastmateColors.terracottaSoft,
                          foreground: RoastmateColors.primary,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: RoastmateSpacing.xs),
                  const Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: RoastmateColors.iconMuted,
                  ),
                ],
              ),
              const SizedBox(height: RoastmateSpacing.md),
              Text(
                method.methodName,
                style: RoastmateText.titleMd.copyWith(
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
              const SizedBox(height: RoastmateSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: BrewMetricTile(
                      icon: Icons.scale_outlined,
                      label: 'Rasio',
                      value: recipe.ratioLabel,
                    ),
                  ),
                  const SizedBox(width: RoastmateSpacing.sm),
                  Expanded(
                    child: BrewMetricTile(
                      icon: Icons.thermostat_outlined,
                      label: 'Suhu',
                      value: recipe.tempLabel,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: RoastmateSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: BrewMetricTile(
                      icon: Icons.grain,
                      label: 'Grind',
                      value: recipe.grindLabel,
                    ),
                  ),
                  const SizedBox(width: RoastmateSpacing.sm),
                  Expanded(
                    child: BrewMetricTile(
                      icon: Icons.timer_outlined,
                      label: 'Waktu',
                      value: recipe.timeLabel,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: RoastmateSpacing.md),
              const Divider(
                height: 1,
                thickness: 1,
                color: RoastmateColors.borderDefault,
              ),
              const SizedBox(height: RoastmateSpacing.sm),
              Row(
                children: [
                  const Icon(
                    Icons.menu_book_outlined,
                    size: 16,
                    color: RoastmateColors.textSecondary,
                  ),
                  const SizedBox(width: RoastmateSpacing.xs),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          source == null
                              ? '${recipe.source} · Sumber belum tercatat'
                              : '${recipe.source} · ${source.author}',
                          style: RoastmateText.bodySm.copyWith(
                            color: RoastmateColors.textSecondary,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  if (source != null)
                    TextButton.icon(
                      key: ValueKey('guide_source_${recipe.recipeId}'),
                      onPressed: () => _openSource(context, source),
                      icon: const Icon(Icons.open_in_new, size: 14),
                      label: Text(
                        'Buka referensi',
                        style: RoastmateText.labelMd.copyWith(
                          color: RoastmateColors.primary,
                        ),
                      ),
                      style: TextButton.styleFrom(
                        foregroundColor: RoastmateColors.primary,
                        padding: const EdgeInsets.symmetric(
                          horizontal: RoastmateSpacing.sm,
                          vertical: RoastmateSpacing.xs,
                        ),
                        minimumSize: const Size(0, 36),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _badge(
    String label, {
    required Color background,
    required Color foreground,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: RoastmateSpacing.sm,
        vertical: RoastmateSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(RoastmateRadius.full),
      ),
      child: Text(
        label,
        style: RoastmateText.labelSm.copyWith(color: foreground),
      ),
    );
  }
}
