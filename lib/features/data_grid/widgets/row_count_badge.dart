import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_spacing.dart';
import '../../../theme/app_typography.dart';

class RowCountBadge extends StatelessWidget {
  final int count;
  final Duration? duration;

  const RowCountBadge({super.key, required this.count, this.duration});

  @override
  Widget build(BuildContext context) {
    final formatter = NumberFormat('#,###');
    final formattedCount = formatter.format(count);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$formattedCount rows',
          style: AppTypography.subtitle.copyWith(
            fontWeight: FontWeight.w600,
            color: AppColors.neutral8,
          ),
        ),
        if (duration != null && duration! > Duration.zero) ...[
          const SizedBox(width: AppSpacing.xs),
          Text(
            '(${duration!.inMilliseconds} ms)',
            style: AppTypography.body.copyWith(color: AppColors.neutral7),
          ),
        ],
      ],
    );
  }
}
