import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/roastmate_colors.dart';
import '../../../../core/theme/roastmate_text.dart';
import '../../../../core/theme/roastmate_spacing.dart';
import '../../../../core/theme/roastmate_radius.dart';
import '../../data/profile_repository.dart';

/// Async state sederhana untuk section statistik.
sealed class StatsState {
  const StatsState();
}

class StatsLoading extends StatsState {
  const StatsLoading();
}

class StatsError extends StatsState {
  const StatsError();
}

class StatsData extends StatsState {
  const StatsData(this.stats);

  final ProfileStats stats;
}

class StatsSection extends StatefulWidget {
  const StatsSection({super.key, required this.repository});

  final ProfileRepository repository;

  @override
  State<StatsSection> createState() => _StatsSectionState();
}

class _StatsSectionState extends State<StatsSection> {
  StatsState _state = const StatsLoading();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _state = const StatsLoading());
    try {
      final stats = await widget.repository.loadStats();
      if (!mounted) return;
      setState(() => _state = StatsData(stats));
    } catch (_) {
      if (!mounted) return;
      setState(() => _state = const StatsError());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'STATISTIK',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: RoastmateColors.textSecondary,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                ),
                if (_state is StatsError)
                  IconButton(
                    tooltip: 'Muat ulang',
                    icon: const Icon(Icons.refresh, size: 20),
                    onPressed: _load,
                  ),
              ],
            ),
            const SizedBox(height: RoastmateSpacing.md),
            switch (_state) {
              StatsLoading() => const Center(
                  child: Padding(
                    padding: EdgeInsets.all(RoastmateSpacing.lg),
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              StatsError() => const Padding(
                  padding: EdgeInsets.symmetric(vertical: RoastmateSpacing.lg),
                  child: Row(
                    children: [
                      Icon(
                        Icons.wifi_off_outlined,
                        size: 20,
                        color: RoastmateColors.textSecondary,
                      ),
                      SizedBox(width: RoastmateSpacing.sm),
                      Expanded(
                        child: Text(
                          'Statistik butuh koneksi internet. '
                          'Coba lagi saat online.',
                        ),
                      ),
                    ],
                  ),
                ),
              StatsData(:final stats) => _buildData(stats),
            },
          ],
        ),
      ),
    );
  }

  Widget _buildData(ProfileStats stats) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: _StatTile(
                icon: Icons.camera_alt_outlined,
                label: 'Total Scan',
                value: '${stats.totalScans}',
              ),
            ),
            const SizedBox(width: RoastmateSpacing.sm),
            Expanded(
              child: _StatTile(
                icon: Icons.local_cafe_outlined,
                label: 'Resep Simpan',
                value: '${stats.totalRecipes}',
              ),
            ),
            const SizedBox(width: RoastmateSpacing.sm),
            Expanded(
              child: _StatTile(
                icon: Icons.star_outline,
                label: 'Rata-rata Skor',
                value: '${stats.avgScore}/100',
              ),
            ),
          ],
        ),
        if (stats.speciesCounts.isNotEmpty) ...[
          const SizedBox(height: RoastmateSpacing.lg),
          _SpeciesBars(counts: stats.speciesCounts),
        ],
        if (stats.lastScanAt != null) ...[
          const SizedBox(height: RoastmateSpacing.md),
          Text(
            'Scan terakhir: ${_formatLastScan(stats.lastScanAt!)}',
            style: RoastmateText.labelSm.copyWith(
              color: RoastmateColors.textSecondary,
            ),
          ),
        ],
      ],
    );
  }

  String _formatLastScan(String iso) {
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return iso;
    return '${parsed.day} ${_months[parsed.month - 1]} ${parsed.year}';
  }

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(RoastmateSpacing.md),
      decoration: BoxDecoration(
        color: RoastmateColors.surfaceContainer,
        borderRadius: BorderRadius.circular(RoastmateRadius.medium),
      ),
      child: Column(
        children: [
          Icon(icon, size: 20, color: RoastmateColors.primary),
          const SizedBox(height: RoastmateSpacing.xs),
          Text(
            value,
            style: RoastmateText.titleMd.copyWith(
              color: RoastmateColors.textPrimary,
            ),
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: RoastmateText.labelSm.copyWith(
              color: RoastmateColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _SpeciesBars extends StatelessWidget {
  const _SpeciesBars({required this.counts});

  final Map<String, int> counts;

  @override
  Widget build(BuildContext context) {
    final total = counts.values.fold<int>(0, (sum, n) => sum + n);
    final colors = {
      'Arabica': RoastmateColors.primary,
      'Robusta': RoastmateColors.secondary,
      'Liberika': RoastmateColors.tertiary,
      'Mixed': RoastmateColors.textSecondary,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'KOMPOSISI SPECIES',
          style: RoastmateText.labelSm.copyWith(
            color: RoastmateColors.textSecondary,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: RoastmateSpacing.sm),
        for (final entry in counts.entries) ...[
          Row(
            children: [
              SizedBox(
                width: 64,
                child: Text(
                  entry.key,
                  style: RoastmateText.labelSm.copyWith(
                    color: RoastmateColors.textPrimary,
                  ),
                ),
              ),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(RoastmateRadius.full),
                  child: LinearProgressIndicator(
                    value: total == 0 ? 0 : entry.value / total,
                    minHeight: 6,
                    backgroundColor: RoastmateColors.surfaceContainer,
                    color: colors[entry.key] ?? RoastmateColors.primary,
                  ),
                ),
              ),
              const SizedBox(width: RoastmateSpacing.sm),
              SizedBox(
                width: 24,
                child: Text(
                  '${entry.value}',
                  textAlign: TextAlign.right,
                  style: RoastmateText.labelSm.copyWith(
                    color: RoastmateColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: RoastmateSpacing.xs),
        ],
      ],
    );
  }
}
