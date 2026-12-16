import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import 'package:production_tracker/domain/calculations.dart';
import 'package:production_tracker/domain/forecast.dart';
import 'package:production_tracker/l10n/app_strings.dart';
import 'package:production_tracker/models/summaries.dart';
import 'package:production_tracker/theme/app_theme.dart';
import 'package:production_tracker/widgets/app_card.dart';

// Charts built with the fl_chart package. One series per chart, so no legend
// box is needed for the line chart (the card's caption names it); the job
// chart has several lines and therefore a legend. Touching a line shows the
// exact value.

TextStyle get _axisStyle => AppText.caption.copyWith(letterSpacing: 0, fontWeight: FontWeight.w600);

/// Short date for chart axes: "10-14".
String _short(DateTime d) => '${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Earnings (or payout) per day as a smooth line with a soft area below.
/// On a gradient card the line, area and axis labels turn white.
class DailyLineChart extends StatelessWidget {
  const DailyLineChart({super.key, required this.days, this.height = 150});

  final List<DayTotal> days;
  final double height;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    if (days.isEmpty) return SizedBox(height: height);
    final hero = CardTone.isHero(context);

    final maxY = days.map((d) => d.amountCents).fold<int>(0, math.max);
    final labelEvery = math.max(1, (days.length / 4).ceil());

    return SizedBox(
      height: height,
      child: LineChart(
        LineChartData(
          // One day only (e.g. "Today"): put the point in the middle.
          minX: days.length == 1 ? -1 : 0,
          maxX: days.length == 1 ? 1 : (days.length - 1).toDouble(),
          minY: 0,
          maxY: maxY <= 0 ? 100 : maxY * (days.length == 1 ? 2 : 1.15), // one point: vertically centred too
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 24,
                interval: 1,
                getTitlesWidget: (value, meta) {
                  final i = value.round();
                  final show = i >= 0 && i < days.length && (i % labelEvery == 0 || i == days.length - 1);
                  if (!show || value != i.toDouble()) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      _short(days[i].date),
                      style: hero ? _axisStyle.copyWith(color: AppColors.onHeroMuted) : _axisStyle,
                    ),
                  );
                },
              ),
            ),
          ),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => AppColors.dark,
              // Keep the label inside the chart at the first/last day.
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              getTooltipItems: (spots) => [
                for (final spot in spots)
                  LineTooltipItem(
                    '${s.date(days[spot.x.round()].date)}\n${s.money(days[spot.x.round()].amountCents)}',
                    const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12),
                  ),
              ],
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: [
                for (var i = 0; i < days.length; i++) FlSpot(i.toDouble(), days[i].amountCents.toDouble()),
              ],
              isCurved: days.length > 2,
              curveSmoothness: 0.25,
              preventCurveOverShooting: true,
              color: hero ? AppColors.onHero : AppColors.accent,
              barWidth: 3,
              isStrokeCapRound: true,
              dotData: FlDotData(show: days.length <= 2),
              belowBarData: BarAreaData(show: true, color: hero ? AppColors.onHeroTrack : AppColors.accentFill),
            ),
          ],
        ),
      ),
    );
  }
}

/// A donut of open jobs by forecast status, with the total in the middle
/// and a legend (count + word + color) next to it.
class StatusDonut extends StatelessWidget {
  const StatusDonut({super.key, required this.counts, required this.centerLabel});

  final Map<ForecastStatus, int> counts;
  final String centerLabel;


  static const _colors = {
    ForecastStatus.onTrack: AppColors.successMark,
    ForecastStatus.atRisk: AppColors.dangerMark,
    ForecastStatus.noData: AppColors.line,
    ForecastStatus.done: AppColors.accent,
  };

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final total = counts.values.fold<int>(0, (a, b) => a + b);
    final shown = [
      for (final status in [ForecastStatus.onTrack, ForecastStatus.atRisk, ForecastStatus.noData, ForecastStatus.done])
        if ((counts[status] ?? 0) > 0) status,
    ];

    final donut = SizedBox(
      width: 120,
      height: 120,
      child: Stack(
        alignment: Alignment.center,
        children: [
          PieChart(
            PieChartData(
              sectionsSpace: total > 1 ? 3 : 0,
              centerSpaceRadius: 42,
              startDegreeOffset: -90,
              sections: total == 0
                  ? [PieChartSectionData(value: 1, color: AppColors.line, radius: 14, showTitle: false)]
                  : [
                      for (final status in shown)
                        PieChartSectionData(
                          value: counts[status]!.toDouble(),
                          color: _colors[status],
                          radius: 14,
                          showTitle: false,
                        ),
                    ],
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(s.number(total), style: AppText.number),
              Text(centerLabel, style: AppText.caption.copyWith(letterSpacing: 0)),
            ],
          ),
        ],
      ),
    );

    final legend = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final status in shown)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min, // only as wide as its text
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(color: _colors[status], shape: BoxShape.circle),
                ),
                const SizedBox(width: 8),
                Text(s.number(counts[status]!), style: AppText.title),
                const SizedBox(width: 6),
                Flexible(child: Text(s.forecastStatus(status), style: AppText.small)),
              ],
            ),
          ),
      ],
    );

    // Side by side when there is room, stacked on narrow screens / big text.
    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth >= 300
          ? Row(children: [donut, const SizedBox(width: 20), Expanded(child: legend)])
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Center(child: donut), const SizedBox(height: 12), legend]),
    );
  }
}

/// Progress towards the deadline:
/// - solid line: actual progress (value-weighted) day by day
/// - dashed line: projected path from today to the expected finish
/// - dashed horizontal line: the target, labelled "100%" on the line itself
/// - vertical line: the deadline (red when the job is at risk)
///
/// Touch shows the actual value (date and %) of the nearest day. The dashed
/// projection has no touch label: its end point was hard to hit, and the
/// expected finish is already shown as text on the job screen.
/// Labels are kept inside the chart, so the first/last day stay readable.
class JobProgressChart extends StatelessWidget {
  const JobProgressChart({
    super.key,
    required this.series,
    required this.startDate,
    required this.deadline,
    required this.forecast,
    this.height = 180,
  });

  final List<ProgressPoint> series;
  final DateTime startDate;
  final DateTime deadline;
  final Forecast forecast;
  final double height;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final start = dateOnly(startDate);
    final today = dateOnly(DateTime.now());

    // The time axis runs from the start to whichever is latest:
    // the deadline, the expected finish, or the last data point.
    var end = dateOnly(deadline);
    for (final d in [forecast.expectedFinish, if (series.isNotEmpty) series.last.date, today]) {
      if (d != null && d.isAfter(end)) end = dateOnly(d);
    }
    final totalDays = math.max(1, daysBetween(start, end)).toDouble();
    double x(DateTime d) => daysBetween(start, d).toDouble().clamp(0.0, totalDays);

    final deadlineColor = forecast.status == ForecastStatus.atRisk ? AppColors.dangerMark : AppColors.muted;
    final last = series.isEmpty ? null : series.last;
    final finish = forecast.expectedFinish;
    final hasProjection = last != null && finish != null && last.progress < 1;

    final lines = <LineChartBarData>[
      LineChartBarData(
        spots: [for (final p in series) FlSpot(x(p.date), p.progress.clamp(0.0, 1.0))],
        color: AppColors.accent,
        barWidth: 3,
        isCurved: false,
        isStrokeCapRound: true,
        dotData: const FlDotData(show: false),
        belowBarData: BarAreaData(show: true, color: AppColors.accentFill),
      ),
      if (hasProjection)
        LineChartBarData(
          spots: [FlSpot(x(last.date), last.progress.clamp(0.0, 1.0)), FlSpot(x(finish), 1)],
          color: AppColors.accentLight,
          barWidth: 3,
          dashArray: [6, 5],
          dotData: const FlDotData(show: false),
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: height,
          child: LineChart(
            LineChartData(
              minX: 0,
              maxX: totalDays,
              minY: 0,
              maxY: 1.1,
              gridData: const FlGridData(show: false),
              borderData: FlBorderData(show: false),
              titlesData: const FlTitlesData(show: false),
              extraLinesData: ExtraLinesData(
                // The target line labels itself ("100%"), so it needs no
                // legend entry - that keeps the legend on one row.
                horizontalLines: [
                  HorizontalLine(
                    y: 1,
                    color: AppColors.muted,
                    strokeWidth: 1,
                    dashArray: [4, 4],
                    label: HorizontalLineLabel(
                      show: true,
                      alignment: Alignment.topLeft,
                      padding: const EdgeInsets.only(left: 2, bottom: 2),
                      style: _axisStyle,
                      labelResolver: (_) => s.percent(1),
                    ),
                  ),
                ],
                verticalLines: [VerticalLine(x: x(deadline), color: deadlineColor, strokeWidth: 2)],
              ),
              lineTouchData: LineTouchData(
                // A thin guide line and a small ringed dot instead of the
                // default thick bar. Nothing for the dashed projection.
                getTouchedSpotIndicator: (bar, indexes) => [
                  for (final _ in indexes)
                    _isProjection(bar)
                        ? null
                        : TouchedSpotIndicatorData(
                            FlLine(color: AppColors.line, strokeWidth: 1.5, dashArray: [3, 3]),
                            FlDotData(
                              getDotPainter: (spot, _, _, _) => FlDotCirclePainter(
                                radius: 5,
                                color: bar.color ?? AppColors.accent,
                                strokeWidth: 2.5,
                                strokeColor: Colors.white,
                              ),
                            ),
                          ),
                ],
                touchTooltipData: LineTouchTooltipData(
                  getTooltipColor: (_) => AppColors.dark,
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  getTooltipItems: (spots) => [
                    for (final spot in spots)
                      _isProjection(spot.bar)
                          ? null
                          : LineTooltipItem(
                              [
                                s.date(DateTime(start.year, start.month, start.day + spot.x.round())),
                                s.percent(spot.y),
                              ].join('\n'),
                              const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12),
                            ),
                  ],
                ),
              ),
              lineBarsData: lines,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: Text(s.date(start), style: _axisStyle)),
            Expanded(child: Text(s.date(end), style: _axisStyle, textAlign: TextAlign.end)),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 16,
          runSpacing: 6,
          children: [
            _Legend(color: AppColors.accent, label: s.actual),
            // Finished jobs have no projection, so no legend entry for it.
            if (hasProjection) _Legend(color: AppColors.accentLight, label: s.projected, dashed: true),
            _Legend(color: deadlineColor, label: s.deadline, vertical: true),
          ],
        ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label, this.dashed = false, this.vertical = false});

  final Color color;
  final String label;
  final bool dashed;
  final bool vertical;

  @override
  Widget build(BuildContext context) {
    final Widget mark;
    if (vertical) {
      mark = Container(width: 2, height: 12, color: color);
    } else if (dashed) {
      mark = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 6, height: 3, color: color),
          const SizedBox(width: 3),
          Container(width: 6, height: 3, color: color),
        ],
      );
    } else {
      mark = Container(width: 15, height: 3, color: color);
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [mark, const SizedBox(width: 6), Flexible(child: Text(label, style: AppText.small))],
    );
  }
}

/// True for the dashed projection line, which shows no touch label.
/// (It is the only dashed line; recognised by style rather than by identity
/// because fl_chart copies the line data while animating.)
bool _isProjection(LineChartBarData bar) => bar.dashArray != null;
