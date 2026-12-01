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
  const HistoryEmptyState({
    super.key,
    required this.variant,
    this.query,
    this.onRetry,
  });

  final EmptyStateVariant variant;
  final String? query;

  /// Bila diberikan, tampilkan tombol "Coba lagi" (dipakai varian offline).
  final VoidCallback? onRetry;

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
        'Riwayat butuh koneksi ke cloud dan sesi login aktif. '
            'Periksa keduanya lalu coba lagi.',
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
          if (onRetry != null) ...[
            const SizedBox(height: RoastmateSpacing.md),
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_outlined, size: 18),
              label: const Text('Coba lagi'),
            ),
          ],
        ],
      ),
    );
  }
}

enum EmptyStateVariant { noResults, noData, offline }
