import 'package:flutter/material.dart';

import '../../../../core/theme/roastmate_colors.dart';
import '../../../../core/theme/roastmate_spacing.dart';
import '../../../../core/theme/roastmate_text.dart';

/// Tiga grup chip filter katalog resep (F11): kepemilikan, species, roast.
class BrewFilterBar extends StatelessWidget {
  const BrewFilterBar({
    super.key,
    required this.ownership,
    required this.speciesFilter,
    required this.roastFilter,
    required this.onOwnership,
    required this.onSpecies,
    required this.onRoast,
  });

  final String ownership;
  final String? speciesFilter;
  final String? roastFilter;
  final ValueChanged<String> onOwnership;
  final ValueChanged<String?> onSpecies;
  final ValueChanged<String?> onRoast;

  static const _ownershipOptions = ['Semua', 'Milikku'];
  static const _speciesOptions = ['Arabica', 'Robusta', 'Mixed'];
  static const _roastOptions = ['Light', 'Medium', 'Dark'];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _group(
          label: 'KEPEMILIKAN',
          children: [
            for (final option in _ownershipOptions)
              _chip(
                label: option,
                selected: ownership == option,
                onSelected: (v) => onOwnership(option),
              ),
          ],
        ),
        const SizedBox(height: RoastmateSpacing.sm),
        _group(
          label: 'SPECIES',
          children: [
            for (final option in _speciesOptions)
              _chip(
                label: option,
                selected: speciesFilter == option,
                onSelected: (v) => onSpecies(speciesFilter == option ? null : option),
              ),
          ],
        ),
        const SizedBox(height: RoastmateSpacing.sm),
        _group(
          label: 'ROAST',
          children: [
            for (final option in _roastOptions)
              _chip(
                label: option,
                selected: roastFilter == option,
                onSelected: (v) => onRoast(roastFilter == option ? null : option),
              ),
          ],
        ),
      ],
    );
  }

  Widget _group({required String label, required List<Widget> children}) {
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
        Wrap(spacing: RoastmateSpacing.sm, children: children),
      ],
    );
  }

  Widget _chip({
    required String label,
    required bool selected,
    required ValueChanged<bool> onSelected,
  }) {
    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: onSelected,
      selectedColor: RoastmateColors.terracottaSoft,
      checkmarkColor: RoastmateColors.primary,
      labelStyle: RoastmateText.labelMd.copyWith(
        color: selected ? RoastmateColors.primary : RoastmateColors.textSecondary,
      ),
      showCheckmark: false,
      side: BorderSide(
        color: selected ? RoastmateColors.primary : RoastmateColors.borderDefault,
      ),
    );
  }
}
