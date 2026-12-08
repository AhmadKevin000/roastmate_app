import 'package:flutter/material.dart';

import '../../../../core/theme/roastmate_radius.dart';
import '../../../../core/theme/roastmate_spacing.dart';
import '../../../../core/theme/roastmate_text.dart';
import '../../domain/entities/coffee_species_preset.dart';

/// Badge varietas kopi (Arabica, Robusta, Liberika, Blend/Mixed) dengan
/// gaya Warm Technical Minimalism.
class SpeciesBadge extends StatelessWidget {
  final String species;
  final bool highlighted;

  const SpeciesBadge({
    super.key,
    required this.species,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    final option = speciesOptionOf(species);
    final style = speciesBadgeStyle(species);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: RoastmateSpacing.sm,
        vertical: RoastmateSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: style.background,
        borderRadius: BorderRadius.circular(RoastmateRadius.full),
        border: Border.all(
          color: highlighted ? style.foreground : style.border,
          width: highlighted ? 1.4 : 1.0,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (style.icon != null) ...[
            Icon(style.icon, size: 12, color: style.foreground),
            const SizedBox(width: 4),
          ],
          Text(
            option.badgeLabel,
            style: RoastmateText.labelSm.copyWith(
              color: style.foreground,
              fontWeight: highlighted ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
