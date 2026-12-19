import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

class JsonViewer extends StatelessWidget {
  final Object? data;
  final EdgeInsetsGeometry padding;

  const JsonViewer({
    super.key,
    required this.data,
    this.padding = AppSpacing.paddingMd,
  });

  TextSpan _buildJsonSpan(String jsonText) {
    final baseStyle = AppTypography.body.copyWith(
      fontFamily: 'monospace',
      color: AppColors.neutral8,
      height: 1.7,
    );
    final tokenRegex = RegExp(
      r'("(?:\\.|[^"\\])*")\s*:|("(?:\\.|[^"\\])*")|\b(true|false)\b|\b(null)\b|(-?\d+(?:\.\d+)?(?:[eE][+-]?\d+)?)',
    );
    final spans = <TextSpan>[];
    var lastEnd = 0;

    for (final match in tokenRegex.allMatches(jsonText)) {
      if (match.start > lastEnd) {
        spans.add(TextSpan(text: jsonText.substring(lastEnd, match.start)));
      }
      if (match.group(1) != null) {
        spans.add(
          TextSpan(
            text: match.group(1),
            style: baseStyle.copyWith(color: AppColors.info),
          ),
        );
        spans.add(
          TextSpan(text: match.group(0)!.substring(match.group(1)!.length)),
        );
      } else if (match.group(2) != null) {
        spans.add(
          TextSpan(
            text: match.group(2),
            style: baseStyle.copyWith(color: AppColors.success),
          ),
        );
      } else if (match.group(3) != null) {
        spans.add(
          TextSpan(
            text: match.group(3),
            style: baseStyle.copyWith(color: AppColors.info),
          ),
        );
      } else if (match.group(4) != null) {
        spans.add(
          TextSpan(
            text: match.group(4),
            style: baseStyle.copyWith(
              color: AppColors.neutral7,
              fontStyle: FontStyle.italic,
            ),
          ),
        );
      } else if (match.group(5) != null) {
        spans.add(
          TextSpan(
            text: match.group(5),
            style: baseStyle.copyWith(color: AppColors.warning),
          ),
        );
      }
      lastEnd = match.end;
    }

    if (lastEnd < jsonText.length) {
      spans.add(TextSpan(text: jsonText.substring(lastEnd)));
    }
    return TextSpan(style: baseStyle, children: spans);
  }

  @override
  Widget build(BuildContext context) {
    final pretty = const JsonEncoder.withIndent('  ').convert(data);
    return Align(
      alignment: Alignment.topLeft,
      child: SingleChildScrollView(
        padding: padding,
        child: SelectableText.rich(_buildJsonSpan(pretty)),
      ),
    );
  }
}
