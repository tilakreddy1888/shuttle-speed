/// Advanced analytics dashboard — speed trends, distribution, and personal records.
library;

import 'dart:math';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:provider/provider.dart';
import '../core/theme.dart';
import '../core/models.dart';
import '../state/app_state.dart';
import '../widgets/common_widgets.dart';

class AnalyticsScreen extends StatelessWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final allSmashes = state.sessions.expand((s) => s.smashes).toList();

    return Scaffold(
      backgroundColor: AppTheme.bgDark,
      appBar: AppBar(title: const Text('Analytics')),
      body: Container(
        decoration: const BoxDecoration(gradient: AppTheme.bgGradient),
        child: allSmashes.isEmpty
            ? _buildEmpty()
            : SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildPersonalRecords(state),
                    const SizedBox(height: 24),
                    _buildSpeedTrendChart(state),
                    const SizedBox(height: 24),
                    _buildSpeedDistribution(allSmashes),
                    const SizedBox(height: 24),
                    _buildSessionComparison(state),
                    const SizedBox(height: 24),
                    _buildConsistencyCard(allSmashes),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.bar_chart, size: 64,
              color: AppTheme.textMuted.withValues(alpha: 0.3)),
          const SizedBox(height: 16),
          const Text(
            'No Data Yet',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Analyze some smashes to see your analytics',
            style: TextStyle(color: AppTheme.textMuted),
          ),
        ],
      ),
    );
  }

  // ── Personal Records ───────────────────────────────────
  Widget _buildPersonalRecords(AppState state) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader('PERSONAL RECORDS', Icons.emoji_events),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _recordCard(
                label: 'Fastest Smash',
                value: state.allTimeFastest.toStringAsFixed(0),
                unit: 'km/h',
                icon: Icons.bolt,
                color: AppTheme.accent,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _recordCard(
                label: 'Average Speed',
                value: state.averageSpeed.toStringAsFixed(0),
                unit: 'km/h',
                icon: Icons.speed,
                color: AppTheme.primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _recordCard(
                label: 'Total Sessions',
                value: '${state.sessions.length}',
                unit: '',
                icon: Icons.folder_open,
                color: AppTheme.success,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _recordCard(
                label: 'Total Smashes',
                value: '${state.totalSmashesRecorded}',
                unit: '',
                icon: Icons.sports_tennis,
                color: AppTheme.info,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _recordCard({
    required String label,
    required String value,
    required String unit,
    required IconData icon,
    required Color color,
  }) {
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
              if (unit.isNotEmpty) ...[
                const SizedBox(width: 4),
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    unit,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppTheme.textMuted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: AppTheme.textMuted,
            ),
          ),
        ],
      ),
    );
  }

  // ── Speed Trend Chart ──────────────────────────────────
  Widget _buildSpeedTrendChart(AppState state) {
    final sessions = state.sessions;
    if (sessions.isEmpty) return const SizedBox();

    final spots = <FlSpot>[];
    for (int i = 0; i < sessions.length; i++) {
      spots.add(FlSpot(i.toDouble(), sessions[i].fastestSmash));
    }

    final maxY = spots.map((s) => s.y).reduce(max);
    final minY = spots.map((s) => s.y).reduce(min);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader('SPEED TREND', Icons.trending_up),
        const SizedBox(height: 12),
        GlassCard(
          padding: const EdgeInsets.fromLTRB(12, 20, 20, 12),
          child: SizedBox(
            height: 200,
            child: LineChart(
              LineChartData(
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: 50,
                  getDrawingHorizontalLine: (value) => FlLine(
                    color: AppTheme.divider,
                    strokeWidth: 0.5,
                  ),
                ),
                titlesData: FlTitlesData(
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 40,
                      interval: 50,
                      getTitlesWidget: (value, meta) => Text(
                        '${value.toInt()}',
                        style: const TextStyle(
                          fontSize: 10,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 1,
                      getTitlesWidget: (value, meta) {
                        if (value.toInt() >= sessions.length) {
                          return const SizedBox();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            'S${value.toInt() + 1}',
                            style: const TextStyle(
                              fontSize: 10,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                ),
                borderData: FlBorderData(show: false),
                minY: (minY - 30).clamp(0, double.infinity),
                maxY: maxY + 30,
                lineBarsData: [
                  LineChartBarData(
                    spots: spots,
                    isCurved: true,
                    curveSmoothness: 0.3,
                    gradient: AppTheme.accentGradient,
                    barWidth: 3,
                    dotData: FlDotData(
                      show: true,
                      getDotPainter: (spot, percent, barData, index) =>
                          FlDotCirclePainter(
                        radius: 4,
                        color: AppTheme.accent,
                        strokeWidth: 2,
                        strokeColor: AppTheme.bgDark,
                      ),
                    ),
                    belowBarData: BarAreaData(
                      show: true,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          AppTheme.accent.withValues(alpha: 0.3),
                          AppTheme.accent.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ── Speed Distribution ─────────────────────────────────
  Widget _buildSpeedDistribution(List<SmashResult> allSmashes) {
    if (allSmashes.isEmpty) return const SizedBox();

    // Create speed buckets: 100-150, 150-200, 200-250, 250-300, 300+
    final buckets = <String, int>{
      '100-150': 0,
      '150-200': 0,
      '200-250': 0,
      '250-300': 0,
      '300+': 0,
    };

    for (final smash in allSmashes) {
      final speed = smash.initialSpeedKmh;
      if (speed < 150) {
        buckets['100-150'] = buckets['100-150']! + 1;
      } else if (speed < 200) {
        buckets['150-200'] = buckets['150-200']! + 1;
      } else if (speed < 250) {
        buckets['200-250'] = buckets['200-250']! + 1;
      } else if (speed < 300) {
        buckets['250-300'] = buckets['250-300']! + 1;
      } else {
        buckets['300+'] = buckets['300+']! + 1;
      }
    }

    final colors = [
      AppTheme.info,
      AppTheme.primary,
      AppTheme.success,
      AppTheme.accent,
      AppTheme.warning,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader('SPEED DISTRIBUTION', Icons.bar_chart),
        const SizedBox(height: 12),
        GlassCard(
          padding: const EdgeInsets.fromLTRB(12, 20, 20, 12),
          child: SizedBox(
            height: 180,
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                barTouchData: BarTouchData(
                  enabled: true,
                  touchTooltipData: BarTouchTooltipData(
                    tooltipPadding: const EdgeInsets.all(8),
                    tooltipMargin: 8,
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      final label = buckets.keys.elementAt(group.x.toInt());
                      return BarTooltipItem(
                        '$label km/h\n${rod.toY.toInt()} smashes',
                        const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      );
                    },
                  ),
                ),
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  leftTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        final idx = value.toInt();
                        if (idx >= buckets.length) return const SizedBox();
                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            buckets.keys.elementAt(idx),
                            style: const TextStyle(
                              fontSize: 9,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: List.generate(buckets.length, (i) {
                  final count = buckets.values.elementAt(i).toDouble();
                  return BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: count,
                        width: 28,
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(6)),
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [
                            colors[i].withValues(alpha: 0.6),
                            colors[i],
                          ],
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ── Session Comparison ─────────────────────────────────
  Widget _buildSessionComparison(AppState state) {
    final sessions = state.sessions;
    if (sessions.length < 2) return const SizedBox();

    // Show last 5 sessions
    final recentSessions = sessions.length > 5
        ? sessions.sublist(sessions.length - 5)
        : sessions;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader('SESSION COMPARISON', Icons.compare_arrows),
        const SizedBox(height: 12),
        GlassCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              // Header row
              const Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: Text('Session',
                        style: TextStyle(
                            fontSize: 11, color: AppTheme.textMuted)),
                  ),
                  Expanded(
                    child: Text('Fastest',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 11, color: AppTheme.textMuted)),
                  ),
                  Expanded(
                    child: Text('Avg',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 11, color: AppTheme.textMuted)),
                  ),
                  Expanded(
                    child: Text('Count',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 11, color: AppTheme.textMuted)),
                  ),
                ],
              ),
              const Divider(color: AppTheme.divider, height: 16),
              ...recentSessions.asMap().entries.map((entry) {
                final session = entry.value;
                final isBest = session.fastestSmash == state.allTimeFastest;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: Row(
                          children: [
                            if (isBest)
                              const Icon(Icons.star,
                                  size: 14, color: AppTheme.accent),
                            if (isBest) const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                _formatDate(session.date),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: isBest
                                      ? AppTheme.accent
                                      : AppTheme.textPrimary,
                                  fontWeight: isBest
                                      ? FontWeight.w700
                                      : FontWeight.w400,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Text(
                          session.fastestSmash.toStringAsFixed(0),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: isBest
                                ? AppTheme.accent
                                : AppTheme.textPrimary,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          session.averageSmash.toStringAsFixed(0),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          '${session.smashes.length}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
      ],
    );
  }

  // ── Consistency Score ───────────────────────────────────
  Widget _buildConsistencyCard(List<SmashResult> allSmashes) {
    if (allSmashes.length < 3) return const SizedBox();

    final speeds = allSmashes.map((s) => s.initialSpeedKmh).toList();
    final mean = speeds.reduce((a, b) => a + b) / speeds.length;
    final variance =
        speeds.map((s) => pow(s - mean, 2)).reduce((a, b) => a + b) /
            speeds.length;
    final stdDev = sqrt(variance);
    final cv = (stdDev / mean) * 100; // Coefficient of variation

    String rating;
    Color ratingColor;
    String description;

    if (cv < 8) {
      rating = 'ELITE';
      ratingColor = AppTheme.accent;
      description = 'Your smash speed is remarkably consistent!';
    } else if (cv < 15) {
      rating = 'GOOD';
      ratingColor = AppTheme.success;
      description = 'Solid consistency. Keep practicing for elite level.';
    } else if (cv < 25) {
      rating = 'AVERAGE';
      ratingColor = AppTheme.warning;
      description = 'Room for improvement in shot consistency.';
    } else {
      rating = 'DEVELOPING';
      ratingColor = AppTheme.info;
      description = 'Focus on form consistency to improve scores.';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader('CONSISTENCY', Icons.tune),
        const SizedBox(height: 12),
        GlassCard(
          borderColor: ratingColor.withValues(alpha: 0.3),
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        rating,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: ratingColor,
                          letterSpacing: 2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        description,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: ratingColor, width: 3),
                    ),
                    child: Center(
                      child: Text(
                        '${cv.toStringAsFixed(0)}%',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: ratingColor,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  _consistencyStat('Mean', '${mean.toStringAsFixed(0)} km/h'),
                  _consistencyStat('Std Dev', '±${stdDev.toStringAsFixed(1)}'),
                  _consistencyStat('Samples', '${allSmashes.length}'),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _consistencyStat(String label, String value) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(fontSize: 10, color: AppTheme.textMuted),
          ),
        ],
      ),
    );
  }

  // ── Helpers ────────────────────────────────────────────
  Widget _sectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppTheme.textMuted),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppTheme.textMuted,
            letterSpacing: 1.5,
          ),
        ),
      ],
    );
  }

  String _formatDate(DateTime date) {
    final months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${date.day} ${months[date.month - 1]}';
  }
}
