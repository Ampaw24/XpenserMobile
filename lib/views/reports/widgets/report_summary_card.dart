import 'package:expenser/core/constants/app_icons.dart';
import 'package:expenser/core/constants/branding.dart';
import 'package:expenser/core/utils/formatters/date_labels.dart';
import 'package:expenser/core/utils/formatters/money.dart';
import 'package:expenser/core/utils/formatters/report_labels.dart';
import 'package:expenser/core/utils/responsive/responsive.dart';
import 'package:expenser/core/utils/theme/app_motion.dart';
import 'package:expenser/core/utils/theme/app_palette.dart';
import 'package:expenser/models/financial_report.dart';
import 'package:flutter/material.dart';

/// Hero card: net cash flow, income vs spending and the period comparison.
class ReportSummaryCard extends StatelessWidget {
  const ReportSummaryCard({super.key, required this.report});

  final FinancialReport report;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(context.rs(24));
    final note = reportCurrencyNote(report);

    return Container(
      padding: EdgeInsets.all(context.rs(20)),
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            palette.hero,
            Color.lerp(palette.hero, AppBrand.tealPrimary, 0.6)!,
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: AppBrand.spruceDark.withValues(alpha: isDark ? 0.45 : 0.2),
            blurRadius: context.rs(24),
            offset: Offset(0, context.rs(10)),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _TitleRow(report: report),
          SizedBox(height: context.rs(10)),
          _AnimatedMoney(
            value: report.net,
            currency: report.currency,
            signed: true,
            style: TextStyle(
              fontSize: context.rs(32),
              fontWeight: FontWeight.w700,
              letterSpacing: -0.8,
              color: palette.onHero,
            ),
          ),
          SizedBox(height: context.rs(4)),
          Text(
            dateRangeLabel(report.range.start, report.range.end),
            style: TextStyle(
              fontSize: context.rs(12),
              color: palette.onHeroMuted,
            ),
          ),
          SizedBox(height: context.rs(18)),
          Row(
            children: [
              Expanded(
                child: _FlowStat(
                  icon: AppIcons.arrowDown,
                  label: 'Income',
                  value: report.income,
                  currency: report.currency,
                  color: palette.onHeroSuccess,
                ),
              ),
              SizedBox(width: context.rs(12)),
              Expanded(
                child: _FlowStat(
                  icon: AppIcons.arrowUp,
                  label: 'Spent',
                  value: report.expense,
                  currency: report.currency,
                  color: palette.onHeroDanger,
                ),
              ),
            ],
          ),
          if (expenseChangeLabel(report) case final change?) ...[
            SizedBox(height: context.rs(14)),
            _TrendChip(label: change, isIncrease: report.expenseChange! > 0),
          ],
          if (note != null) ...[
            SizedBox(height: context.rs(10)),
            Text(
              note,
              style: TextStyle(
                fontSize: context.rs(11),
                color:
                    report.unconvertedCurrencies.isEmpty
                        ? palette.onHeroMuted
                        : palette.onHeroWarning,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TitleRow extends StatelessWidget {
  const _TitleRow({required this.report});

  final FinancialReport report;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final rate = report.savingsRate;

    return Row(
      children: [
        Expanded(
          child: Text(
            'Net cash flow',
            style: TextStyle(
              fontSize: context.rs(13),
              fontWeight: FontWeight.w500,
              color: palette.onHeroMuted,
            ),
          ),
        ),
        if (rate != null)
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: context.rs(10),
              vertical: context.rs(5),
            ),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(context.rs(20)),
            ),
            child: Text(
              'Savings rate ${percentLabel(rate)}',
              style: TextStyle(
                fontSize: context.rs(11.5),
                fontWeight: FontWeight.w600,
                color: rate >= 0 ? palette.onHeroSuccess : palette.onHeroDanger,
              ),
            ),
          ),
      ],
    );
  }
}

class _FlowStat extends StatelessWidget {
  const _FlowStat({
    required this.icon,
    required this.label,
    required this.value,
    required this.currency,
    required this.color,
  });

  final IconData icon;
  final String label;
  final double value;
  final String currency;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: EdgeInsets.all(context.rs(12)),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(context.rs(16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: EdgeInsets.all(context.rs(4)),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: context.rs(12), color: color),
              ),
              SizedBox(width: context.rs(6)),
              Text(
                label,
                style: TextStyle(
                  fontSize: context.rs(12),
                  color: palette.onHeroMuted,
                ),
              ),
            ],
          ),
          SizedBox(height: context.rs(6)),
          _AnimatedMoney(
            value: value,
            currency: currency,
            style: TextStyle(
              fontSize: context.rs(15),
              fontWeight: FontWeight.w700,
              color: palette.onHero,
            ),
          ),
        ],
      ),
    );
  }
}

class _TrendChip extends StatelessWidget {
  const _TrendChip({required this.label, required this.isIncrease});

  final String label;

  /// Spending went up, which is shown as a warning.
  final bool isIncrease;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final color = isIncrease ? palette.onHeroWarning : palette.onHeroSuccess;
    return Row(
      children: [
        Icon(
          isIncrease ? Icons.trending_up_rounded : Icons.trending_down_rounded,
          size: context.rs(16),
          color: color,
        ),
        SizedBox(width: context.rs(6)),
        Expanded(
          child: Text(
            'Spending $label',
            style: TextStyle(fontSize: context.rs(12), color: color),
          ),
        ),
      ],
    );
  }
}

/// Counts up to [value] when it changes; instant under reduced motion.
class _AnimatedMoney extends StatelessWidget {
  const _AnimatedMoney({
    required this.value,
    required this.currency,
    required this.style,
    this.signed = false,
  });

  final double value;
  final String currency;
  final TextStyle style;
  final bool signed;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: value),
      duration: AppMotion.reduced(context) ? Duration.zero : AppMotion.page,
      curve: AppMotion.enter,
      builder: (context, animated, _) {
        final prefix = signed && animated > 0 ? '+' : '';
        return FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            '$prefix${formatMoney(animated, currency)}',
            maxLines: 1,
            style: style,
          ),
        );
      },
    );
  }
}
