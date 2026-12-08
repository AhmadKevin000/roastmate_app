import 'package:flutter/material.dart';

import '../../../../core/theme/roastmate_colors.dart';

/// Pilihan varietas / jenis kopi kanonik sesuai constraint SQLite `species`.
class CoffeeSpeciesOption {
  /// Nilai kanonik tersimpan di SQLite (`Arabica`, `Robusta`, `Liberika`, `Mixed`).
  final String value;

  /// Label yang ramah pengguna di UI form (mis. `Arabika`, `Blend`).
  final String formLabel;

  /// Label badge pada kartu dan detail resep.
  final String badgeLabel;

  /// Kata kunci pencarian tambahan (lowercase) agar pencarian fleksibel.
  final List<String> searchAliases;

  const CoffeeSpeciesOption({
    required this.value,
    required this.formLabel,
    required this.badgeLabel,
    required this.searchAliases,
  });
}

/// Daftar varietas kopi kanonik beserta alias pencarian.
const List<CoffeeSpeciesOption> kCoffeeSpeciesOptions = [
  CoffeeSpeciesOption(
    value: 'Arabica',
    formLabel: 'Arabika',
    badgeLabel: 'Arabica',
    searchAliases: ['arabica', 'arabika'],
  ),
  CoffeeSpeciesOption(
    value: 'Robusta',
    formLabel: 'Robusta',
    badgeLabel: 'Robusta',
    searchAliases: ['robusta'],
  ),
  CoffeeSpeciesOption(
    value: 'Liberika',
    formLabel: 'Liberika',
    badgeLabel: 'Liberika',
    searchAliases: ['liberika', 'liberica', 'jackfruit'],
  ),
  CoffeeSpeciesOption(
    value: 'Mixed',
    formLabel: 'Blend',
    badgeLabel: 'Blend (Mixed)',
    searchAliases: ['mixed', 'blend', 'campuran'],
  ),
];

/// Cari metadata [CoffeeSpeciesOption] berdasarkan nilai DB.
CoffeeSpeciesOption speciesOptionOf(String species) {
  for (final option in kCoffeeSpeciesOptions) {
    if (option.value.toLowerCase() == species.trim().toLowerCase()) {
      return option;
    }
  }
  return kCoffeeSpeciesOptions.first;
}

/// Token warna & ikon untuk badge spesies kopi (Warm Technical Minimalism).
class SpeciesBadgeStyle {
  final Color background;
  final Color foreground;
  final Color border;
  final IconData? icon;

  const SpeciesBadgeStyle({
    required this.background,
    required this.foreground,
    required this.border,
    this.icon,
  });
}

SpeciesBadgeStyle speciesBadgeStyle(String species) {
  switch (species.trim().toLowerCase()) {
    case 'liberika':
      return SpeciesBadgeStyle(
        background: const Color(0xFFE1E8D8), // brand-sage-soft
        foreground: RoastmateColors.tertiary,
        border: RoastmateColors.tertiary.withValues(alpha: 0.35),
        icon: Icons.eco_outlined,
      );
    case 'robusta':
      return SpeciesBadgeStyle(
        background: RoastmateColors.terracottaSoft,
        foreground: RoastmateColors.secondary,
        border: RoastmateColors.secondary.withValues(alpha: 0.3),
        icon: Icons.local_fire_department_outlined,
      );
    case 'mixed':
      return SpeciesBadgeStyle(
        background: RoastmateColors.surfaceContainer,
        foreground: RoastmateColors.textSecondary,
        border: RoastmateColors.borderDefault,
        icon: Icons.merge_type_rounded,
      );
    case 'arabica':
    default:
      return SpeciesBadgeStyle(
        background: RoastmateColors.statusInfoContainer,
        foreground: RoastmateColors.statusInfo,
        border: RoastmateColors.statusInfo.withValues(alpha: 0.25),
      );
  }
}

/// Templat parameter seduh rekomendasi khusus untuk karakteristik biji Liberika.
class LiberikaBrewTemplate {
  final String id;
  final String title;
  final String subtitle;
  final String suggestedRecipeName;
  final String methodId;
  final String roastContext;
  final String qualityProfile;
  final double doseG;
  final int waterVolumeMl;
  final String grindSize;
  final int temperatureC;
  final int brewingTimeS;
  final String notes;

  const LiberikaBrewTemplate({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.suggestedRecipeName,
    required this.methodId,
    required this.roastContext,
    required this.qualityProfile,
    required this.doseG,
    required this.waterVolumeMl,
    required this.grindSize,
    required this.temperatureC,
    required this.brewingTimeS,
    required this.notes,
  });
}

/// Kumpulan templat rekomendasi seduh kopi Liberika untuk formulir resep kustom.
const List<LiberikaBrewTemplate> kLiberikaBrewTemplates = [
  LiberikaBrewTemplate(
    id: 'lib_v60',
    title: 'Pour Over 1:16',
    subtitle: 'V60 · 15g : 240ml · 93°C · Medium-Coarse',
    suggestedRecipeName: 'Liberika V60 Aromatik',
    methodId: 'M001',
    roastContext: 'Light/Medium',
    qualityProfile: 'High',
    doseG: 15.0,
    waterVolumeMl: 240,
    grindSize: 'Medium-Coarse',
    temperatureC: 93,
    brewingTimeS: 175,
    notes:
        'Karakter aromatik buah tropis (nangka) & floral Liberika lebih bersih '
        'dengan gilingan medium-coarse dan rasio 1:16 tanpa over-extraction.',
  ),
  LiberikaBrewTemplate(
    id: 'lib_fp',
    title: 'French Press 1:13.9',
    subtitle: 'Immersion · 18g : 250ml · 94°C · Medium-Coarse',
    suggestedRecipeName: 'Liberika French Press Full Body',
    methodId: 'M002',
    roastContext: 'Light',
    qualityProfile: 'Medium',
    doseG: 18.0,
    waterVolumeMl: 250,
    grindSize: 'Medium-Coarse',
    temperatureC: 94,
    brewingTimeS: 200,
    notes:
        'Metode immersion menonjolkan body tebal dan manis alami khas Liberika; '
        'pecahkan crust sekali agar aroma smoky-fruity terbuka merata.',
  ),
  LiberikaBrewTemplate(
    id: 'lib_tubruk',
    title: 'Tubruk 1:17.8',
    subtitle: 'Tubruk · 9g : 160ml · 94°C · Fine',
    suggestedRecipeName: 'Liberika Tubruk Nusantara',
    methodId: 'M003',
    roastContext: 'Medium',
    qualityProfile: 'Medium',
    doseG: 9.0,
    waterVolumeMl: 160,
    grindSize: 'Fine',
    temperatureC: 94,
    brewingTimeS: 190,
    notes:
        'Rasio air lebih longgar membantu menyeimbangkan karakter woody dan '
        'earthy kuat khas Liberika gilingan halus.',
  ),
];
