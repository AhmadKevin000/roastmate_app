import 'package:flutter/material.dart';

import '../../../../core/theme/roastmate_colors.dart';
import '../../../../core/theme/roastmate_radius.dart';
import '../../../../core/theme/roastmate_spacing.dart';
import '../../../../core/theme/roastmate_text.dart';

/// Header Riwayat: judul + jumlah item + tombol ekspor + kolom pencarian.
class HistoryHeader extends StatelessWidget {
  const HistoryHeader({
    super.key,
    required this.totalItems,
    required this.searchController,
    required this.onSearchChanged,
    required this.onClearSearch,
    required this.onExport,
  });

  final int totalItems;
  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onClearSearch;
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Riwayat Analisis',
                    style: RoastmateText.headlineSm.copyWith(
                      color: RoastmateColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: RoastmateSpacing.xs),
                  Text(
                    'Total $totalItems penilaian batch optik tersimpan',
                    style: RoastmateText.bodyMd.copyWith(
                      color: RoastmateColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: RoastmateSpacing.md),
            Material(
              color: RoastmateColors.surfaceContainer,
              borderRadius: BorderRadius.circular(RoastmateRadius.full),
              child: InkWell(
                onTap: onExport,
                borderRadius: BorderRadius.circular(RoastmateRadius.full),
                child: const SizedBox(
                  width: 48,
                  height: 48,
                  child: Icon(Icons.download, color: RoastmateColors.primary),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: RoastmateSpacing.lg),
        TextField(
          controller: searchController,
          onChanged: onSearchChanged,
          decoration: InputDecoration(
            hintText: 'Cari nama, species, roast, tanggal…',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: searchController.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Hapus pencarian',
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: onClearSearch,
                  ),
          ),
        ),
      ],
    );
  }
}
