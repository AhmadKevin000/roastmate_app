import 'package:flutter/material.dart';
import '../../../../core/theme/roastmate_colors.dart';
import '../../../../core/theme/roastmate_text.dart';
import '../../../../core/theme/roastmate_spacing.dart';
import '../../../../core/theme/roastmate_radius.dart';
import '../../../../shared/models/analysis_result.dart';

class QualityScoreCard extends StatelessWidget {
  final InspectionResult result;

  const QualityScoreCard({Key? key, required this.result}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final gradeTokens = RoastmateColors.grade[result.grade.name] ?? RoastmateColors.grade['specialty']!;
    final gradeColor = gradeTokens['color']!;
    final gradeContainer = gradeTokens['container']!;

    Color defectColor;
    Color defectContainer;
    IconData defectIcon;
    if (result.defectRate <= 0.10) {
      defectColor = RoastmateColors.grade['specialty']!['color']!;
      defectContainer = RoastmateColors.grade['specialty']!['container']!;
      defectIcon = Icons.check_circle_outline;
    } else if (result.defectRate <= 0.20) {
      defectColor = RoastmateColors.grade['specialty']!['color']!; // Using green in mockup anyway, wait, mock is Defect Rendah 7.1%. Let's use specialty color for low/med so it matches mock but we text it correct.
      defectContainer = RoastmateColors.grade['specialty']!['container']!;
      defectIcon = Icons.check_circle_outline;
    } else {
      defectColor = RoastmateColors.grade['offGrade']!['color']!;
      defectContainer = RoastmateColors.grade['offGrade']!['container']!;
      defectIcon = Icons.error_outline;
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: RoastmateSpacing.lg),
      padding: const EdgeInsets.all(RoastmateSpacing.lg),
      decoration: BoxDecoration(
        color: RoastmateColors.surface,
        borderRadius: BorderRadius.circular(RoastmateRadius.large),
        border: Border.all(color: RoastmateColors.borderDefault),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D2B2421),
            offset: Offset(0, 1),
            blurRadius: 3,
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Label & badge grade turun ke baris baru bila ruang tidak mencukupi.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: RoastmateSpacing.sm,
            runSpacing: RoastmateSpacing.xs,
            children: [
              Text(
                "SKOR KUALITAS OPTIK",
                style: RoastmateText.labelSm.copyWith(color: RoastmateColors.textSecondary),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: gradeContainer,
                  borderRadius: BorderRadius.circular(RoastmateRadius.full),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.verified, size: 14, color: gradeColor),
                    const SizedBox(width: 4),
                    Text(
                      result.grade.name.toUpperCase(),
                      style: RoastmateText.labelSm.copyWith(color: gradeColor),
                    ),
                  ],
                ),
              )
            ],
          ),
          const SizedBox(height: RoastmateSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                result.qualityScore.toString(),
                style: RoastmateText.displaySm.copyWith(color: RoastmateColors.textPrimary),
              ),
              const SizedBox(width: 4),
              Text(
                "/ 100",
                style: RoastmateText.titleMd.copyWith(color: RoastmateColors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: RoastmateSpacing.md),
          // Chip defect turun ke baris baru bila ruang tidak mencukupi.
          Wrap(
            spacing: RoastmateSpacing.sm,
            runSpacing: RoastmateSpacing.sm,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: defectContainer,
                  borderRadius: BorderRadius.circular(RoastmateRadius.full),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(defectIcon, size: 14, color: defectColor),
                    const SizedBox(width: 4),
                    Text(
                      "${result.defectLabel} (${(result.defectRate * 100).toStringAsFixed(1)}%)",
                      style: RoastmateText.labelSm.copyWith(color: defectColor),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (result.species == 'Mixed' &&
              (result.speciesDistribution?.isNotEmpty ?? false)) ...[
            const SizedBox(height: RoastmateSpacing.md),
            _SpeciesCompositionBlock(
              distribution: result.speciesDistribution!,
            ),
          ],
          const SizedBox(height: RoastmateSpacing.md),
          Text(
            result.summaryText,
            style: RoastmateText.bodyLg.copyWith(color: RoastmateColors.textPrimary),
          ),
        ],
      ),
    );
  }
}

/// Blok estimasi komposisi jenis biji untuk hasil `Mixed` (revisi D-15).
class _SpeciesCompositionBlock extends StatelessWidget {
  final Map<String, double> distribution;

  const _SpeciesCompositionBlock({required this.distribution});

  @override
  Widget build(BuildContext context) {
    final entries = distribution.entries.toList()
      ..sort((a, b) {
        final byValue = b.value.compareTo(a.value);
        if (byValue != 0) return byValue;
        return a.key.compareTo(b.key);
      });

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(RoastmateSpacing.md),
      decoration: BoxDecoration(
        color: RoastmateColors.surfaceContainer,
        borderRadius: BorderRadius.circular(RoastmateRadius.small),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'KOMPOSISI JENIS BIJI (ESTIMASI)',
            style: RoastmateText.labelSm.copyWith(
              color: RoastmateColors.textSecondary,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: RoastmateSpacing.sm),
          for (var i = 0; i < entries.length; i++) ...[
            if (i > 0) const SizedBox(height: RoastmateSpacing.sm),
            _buildBarRow(entries[i]),
          ],
          const SizedBox(height: RoastmateSpacing.sm),
          Text(
            'Estimasi dari confidence model, bukan komposisi laboratorium.',
            style: RoastmateText.bodySm.copyWith(
              color: RoastmateColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBarRow(MapEntry<String, double> entry) {
    final value = entry.value.clamp(0.0, 1.0).toDouble();
    final percent = (entry.value * 100).toStringAsFixed(1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                entry.key,
                style: RoastmateText.labelMd.copyWith(
                  color: RoastmateColors.textPrimary,
                ),
              ),
            ),
            Text(
              '$percent%',
              style: RoastmateText.labelMd.copyWith(
                color: RoastmateColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(RoastmateRadius.full),
          child: LinearProgressIndicator(
            value: value,
            minHeight: 6,
            backgroundColor: RoastmateColors.borderDefault,
            valueColor: AlwaysStoppedAnimation<Color>(
              _speciesColor(entry.key),
            ),
          ),
        ),
      ],
    );
  }

  Color _speciesColor(String species) {
    switch (species) {
      case 'Arabica':
        return RoastmateColors.secondary;
      case 'Robusta':
        return RoastmateColors.primary;
      case 'Liberika':
        return RoastmateColors.tertiary;
      default:
        return RoastmateColors.iconMuted;
    }
  }
}
