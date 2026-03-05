/// Results screen — displays smash analysis results with broadcast-style visuals.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/theme.dart';
import '../core/models.dart';
import '../state/app_state.dart';
import '../widgets/common_widgets.dart';

class ResultsScreen extends StatefulWidget {
  const ResultsScreen({super.key});

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen>
    with TickerProviderStateMixin {
  late AnimationController _speedRevealController;
  late Animation<double> _speedAnimation;

  @override
  void initState() {
    super.initState();
    _speedRevealController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );

    final state = context.read<AppState>();
    final topSpeed = state.currentResults.isNotEmpty
        ? state.currentResults.first.initialSpeedKmh
        : 0.0;

    _speedAnimation = Tween<double>(begin: 0, end: topSpeed).animate(
      CurvedAnimation(
        parent: _speedRevealController,
        curve: Curves.easeOutCubic,
      ),
    );

    // Start the reveal animation
    Future.delayed(const Duration(milliseconds: 300), () {
      if (mounted) _speedRevealController.forward();
    });
  }

  @override
  void dispose() {
    _speedRevealController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final results = state.currentResults;

    return Scaffold(
      backgroundColor: AppTheme.bgDark,
      appBar: AppBar(
        title: const Text('Smash Analysis'),
        actions: [
          IconButton(
            icon: const Icon(Icons.save_outlined),
            onPressed: () {
              state.saveSession();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: const Text('Session saved!'),
                  backgroundColor: AppTheme.success,
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              );
            },
            tooltip: 'Save session',
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(gradient: AppTheme.bgGradient),
        child: results.isEmpty
            ? _buildNoResults()
            : _buildResults(results),
      ),
    );
  }

  Widget _buildNoResults() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.search_off,
            size: 64,
            color: AppTheme.textMuted.withValues(alpha: 0.3),
          ),
          const SizedBox(height: 16),
          const Text(
            'No smashes detected',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Try a video with clear smash shots\nrecorded at 240fps',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.textMuted),
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.arrow_back),
            label: const Text('TRY AGAIN'),
          ),
        ],
      ),
    );
  }

  Widget _buildResults(List<SmashResult> results) {
    final topResult = results.first;
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          // Hero speed display
          _buildHeroSpeed(topResult),
          const SizedBox(height: 24),
          // Speed breakdown
          _buildSpeedBreakdown(topResult),
          const SizedBox(height: 24),
          // Confidence & metadata
          _buildMetadata(topResult),
          const SizedBox(height: 24),
          // All smashes list
          if (results.length > 1) ...[
            _buildAllSmashes(results),
            const SizedBox(height: 24),
          ],
          // Actions
          _buildActions(),
        ],
      ),
    );
  }

  Widget _buildHeroSpeed(SmashResult result) {
    return AnimatedBuilder(
      animation: _speedAnimation,
      builder: (context, _) {
        return Container(
          padding: const EdgeInsets.symmetric(vertical: 32),
          decoration: BoxDecoration(
            color: AppTheme.bgCard.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(AppTheme.radiusLg),
            border: Border.all(
              color: AppTheme.primary.withValues(alpha: 0.2),
            ),
            boxShadow: AppTheme.glowShadow(
              AppTheme.primary.withValues(alpha: 0.1),
            ),
          ),
          child: Column(
            children: [
              const Text(
                '⚡ SMASH SPEED',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.primary,
                  letterSpacing: 4,
                ),
              ),
              const SizedBox(height: 8),
              SpeedRing(
                speed: _speedAnimation.value,
                size: 220,
              ),
              const SizedBox(height: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                decoration: BoxDecoration(
                  color: _confidenceColor(result.confidence).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Confidence: ${(result.confidence * 100).toStringAsFixed(0)}%',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _confidenceColor(result.confidence),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSpeedBreakdown(SmashResult result) {
    return Row(
      children: [
        Expanded(
          child: StatTile(
            label: 'Initial',
            value: result.initialSpeedKmh.toStringAsFixed(1),
            icon: Icons.flash_on,
            valueColor: AppTheme.accent,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: StatTile(
            label: 'Peak',
            value: result.peakSpeedKmh.toStringAsFixed(1),
            icon: Icons.trending_up,
            valueColor: AppTheme.warning,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: StatTile(
            label: 'Average',
            value: result.averageSpeedKmh.toStringAsFixed(1),
            icon: Icons.speed,
            valueColor: AppTheme.primary,
          ),
        ),
      ],
    );
  }

  Widget _buildMetadata(SmashResult result) {
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'ANALYSIS DETAILS',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppTheme.textMuted,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 12),
          _detailRow('Impact Frame', '#${result.impactFrameIndex}'),
          _detailRow('Trajectory Points', '${result.trajectoryPointCount}'),
          _detailRow('Processing Time',
              '${result.processingTime.inMilliseconds}ms'),
          _detailRow(
              'Drag Corrected', result.dragCorrected ? 'Yes ✓' : 'No'),
          _detailRow(
              'Shuttle Model', 'Yonex Mavis 350 (Cd=0.60)'),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: const TextStyle(color: AppTheme.textMuted, fontSize: 13)),
          Text(value,
              style: const TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }

  Widget _buildAllSmashes(List<SmashResult> results) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'ALL DETECTED SMASHES',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppTheme.textMuted,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 12),
        ...results.asMap().entries.map((entry) {
          final i = entry.key;
          final r = entry.value;
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: GlassCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppTheme.accent.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Center(
                      child: Text(
                        '${i + 1}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppTheme.accent,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${r.initialSpeedKmh.toStringAsFixed(1)} km/h',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        Text(
                          'Frame #${r.impactFrameIndex} • ${(r.confidence * 100).toStringAsFixed(0)}% conf',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    r.dragCorrected ? Icons.auto_fix_high : Icons.auto_fix_off,
                    size: 18,
                    color: r.dragCorrected
                        ? AppTheme.success
                        : AppTheme.textMuted,
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildActions() {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.arrow_back),
            label: const Text('BACK'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: GradientButton(
            label: 'Save Session',
            icon: Icons.save,
            onPressed: () {
              context.read<AppState>().saveSession();
              Navigator.popUntil(context, (route) => route.isFirst);
            },
          ),
        ),
      ],
    );
  }

  Color _confidenceColor(double confidence) {
    if (confidence >= 0.8) return AppTheme.success;
    if (confidence >= 0.6) return AppTheme.warning;
    return AppTheme.error;
  }
}
