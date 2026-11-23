import 'package:expenser/core/utils/responsive/responsive.dart';
import 'package:expenser/core/utils/theme/app_palette.dart';
import 'package:expenser/views/budgets/widgets/budget_progress_bar.dart';
import 'package:flutter/material.dart';

/// Icon, title, progress bar and figures; used for budgets and goals.
class ReportProgressRow extends StatelessWidget {
  const ReportProgressRow({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.progress,
    required this.progressLabel,
    required this.detail,
    this.progressColor,
    this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;

  /// 0–1 fill; values above 1 render full.
  final double progress;
  final String progressLabel;

  /// Figures under the bar, e.g. "GHS 120.00 of GHS 500.00".
  final String detail;
  final Color? progressColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final barColor = progressColor ?? color;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(context.rs(12)),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: context.rs(10)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: EdgeInsets.all(context.rs(9)),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(context.rs(12)),
              ),
              child: Icon(icon, size: context.rs(18), color: color),
            ),
            SizedBox(width: context.rs(12)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: context.rs(14),
                            fontWeight: FontWeight.w600,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                      Text(
                        progressLabel,
                        style: TextStyle(
                          fontSize: context.rs(13),
                          fontWeight: FontWeight.w700,
                          color: barColor,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: context.rs(2)),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: context.rs(11.5),
                      color: palette.textSecondary,
                    ),
                  ),
                  SizedBox(height: context.rs(8)),
                  BudgetProgressBar(
                    usage: progress,
                    color: barColor,
                    height: context.rs(6),
                  ),
                  SizedBox(height: context.rs(6)),
                  Text(
                    detail,
                    style: TextStyle(
                      fontSize: context.rs(12),
                      color: palette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
