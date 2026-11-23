import 'package:expenser/core/utils/responsive/responsive.dart';
import 'package:expenser/core/utils/theme/app_motion.dart';
import 'package:expenser/core/utils/theme/app_palette.dart';
import 'package:expenser/models/budget_period.dart';
import 'package:expenser/models/report_period.dart';
import 'package:expenser/viewmodels/report_viewmodel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Horizontally scrolling pills for picking the report period.
class ReportPeriodSelector extends ConsumerWidget {
  const ReportPeriodSelector({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(reportFilterProvider.select((f) => f.period));
    final gutter = context.contentGutter;

    return SizedBox(
      height: context.rs(40),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: gutter),
        itemCount: ReportPeriod.values.length,
        separatorBuilder: (_, __) => SizedBox(width: context.rs(8)),
        itemBuilder: (context, i) {
          final period = ReportPeriod.values[i];
          return _PeriodPill(
            label: period.label,
            icon:
                period == ReportPeriod.custom ? Icons.date_range_rounded : null,
            selected: period == selected,
            onTap: () => _onSelected(context, ref, period),
          );
        },
      ),
    );
  }

  Future<void> _onSelected(
    BuildContext context,
    WidgetRef ref,
    ReportPeriod period,
  ) async {
    final notifier = ref.read(reportFilterProvider.notifier);
    if (period != ReportPeriod.custom) {
      notifier.selectPeriod(period);
      return;
    }
    final now = DateTime.now();
    final current = ref.read(reportFilterProvider).rangeAt(now);
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 10),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: DateTimeRange(start: current.start, end: current.end),
      helpText: 'Report period',
    );
    if (picked == null) return;
    notifier.setCustomRange(BudgetDateRange(picked.start, picked.end));
  }
}

class _PeriodPill extends StatelessWidget {
  const _PeriodPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final foreground = selected ? palette.onAccent : palette.textPrimary;
    final radius = BorderRadius.circular(context.rs(20));

    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: AnimatedContainer(
            duration: AppMotion.fast,
            curve: AppMotion.standard,
            padding: EdgeInsets.symmetric(horizontal: context.rs(16)),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? palette.accent : palette.surface,
              borderRadius: radius,
              border: Border.all(
                color: selected ? palette.accent : palette.border,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: context.rs(15), color: foreground),
                  SizedBox(width: context.rs(6)),
                ],
                Text(
                  label,
                  style: TextStyle(
                    fontSize: context.rs(13),
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: foreground,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
