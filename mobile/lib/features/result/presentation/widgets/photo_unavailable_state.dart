import 'package:flutter/material.dart';

import '../../../../core/theme/roastmate_colors.dart';
import '../../../../core/theme/roastmate_spacing.dart';
import '../../../../core/theme/roastmate_text.dart';

/// State saat foto bukti visual tidak tersedia — dibedakan dari placeholder
/// "belum ada foto" di [AnalysisImage].
class PhotoUnavailableState extends StatelessWidget {
  const PhotoUnavailableState({super.key, required this.reason});

  final String reason;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: RoastmateColors.surfaceContainer,
      padding: const EdgeInsets.all(RoastmateSpacing.lg),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              size: 40,
              color: RoastmateColors.iconMuted,
            ),
            const SizedBox(height: RoastmateSpacing.sm),
            Text(
              reason,
              textAlign: TextAlign.center,
              style: RoastmateText.labelMd.copyWith(
                color: RoastmateColors.textPrimary,
              ),
            ),
            const SizedBox(height: RoastmateSpacing.xs),
            Text(
              'Anotasi bounding box tidak tersedia karena foto tidak tersimpan.',
              textAlign: TextAlign.center,
              style: RoastmateText.labelSm.copyWith(
                color: RoastmateColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
