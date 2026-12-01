import 'package:flutter/material.dart';

import '../../../../core/theme/roastmate_colors.dart';
import '../../../../core/theme/roastmate_radius.dart';
import '../../../../core/theme/roastmate_spacing.dart';
import '../../../../core/theme/roastmate_text.dart';

/// Empty state Riwayat dengan tiga pesan berbeda (F10):
/// - hasil pencarian kosong → "Tidak ada hasil untuk 'q'"
/// - belum ada data → "Belum ada riwayat"
/// - gagal jaringan → "Tidak ada koneksi"
class HistoryEmptyState extends StatelessWidget {
  const HistoryEmptyState({super.key, required this.variant, this.query});

  final EmptyStateVariant variant;
  final String? query;

  @override
  Widget build(BuildContext context) {
    final (icon, title, subtitle) = switch (variant) {
      EmptyStateVariant.noResults => (
          Icons.search_off_outlined,
          "Tidak ada hasil untuk '$query'",
          'Coba kata kunci lain atau hapus filter species.',
        ),
      EmptyStateVariant.noData => (
          Icons.inbox_outlined,
          'Belum ada riwayat untuk filter ini',
          'Coba pilih filter lain atau scan batch baru.',
        ),
      EmptyStateVariant.offline => (
          Icons.wifi_off_outlined,
          'Tidak ada koneksi',
          'Pencarian butuh internet. Periksa koneksi lalu coba lagi.',
        ),
    };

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
          Icon(icon, size: 40, color: RoastmateColors.iconMuted),
          const SizedBox(height: RoastmateSpacing.md),
          Text(
            title,
            textAlign: TextAlign.center,
            style: RoastmateText.titleSm.copyWith(
              color: RoastmateColors.textPrimary,
            ),
          ),
          const SizedBox(height: RoastmateSpacing.xs),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: RoastmateText.bodySm.copyWith(
              color: RoastmateColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

enum EmptyStateVariant { noResults, noData, offline }
