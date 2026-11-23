import 'package:expenser/core/utils/responsive/responsive.dart';
import 'package:expenser/core/utils/theme/app_palette.dart';
import 'package:expenser/core/utils/widgets/app_surface_card.dart';
import 'package:flutter/material.dart';

/// Titled card grouping one part of the report.
class ReportSection extends StatelessWidget {
  const ReportSection({
    super.key,
    required this.title,
    required this.child,
    this.caption,
  });

  final String title;
  final String? caption;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: EdgeInsets.only(top: context.rs(20)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.only(
              left: context.rs(4),
              bottom: context.rs(10),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: context.rs(16),
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                      color: palette.textPrimary,
                    ),
                  ),
                ),
                if (caption != null)
                  Text(
                    caption!,
                    style: TextStyle(
                      fontSize: context.rs(12),
                      color: palette.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
          AppSurfaceCard(padding: EdgeInsets.all(context.rs(16)), child: child),
        ],
      ),
    );
  }
}

/// Muted one-line message for a section with nothing to show.
class ReportSectionEmpty extends StatelessWidget {
  const ReportSectionEmpty(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: context.rs(12)),
      child: Center(
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: context.rs(13),
            color: context.palette.textSecondary,
          ),
        ),
      ),
    );
  }
}
