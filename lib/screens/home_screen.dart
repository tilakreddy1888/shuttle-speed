/// Home screen — the main dashboard of the ShuttleSpeed app.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/theme.dart';
import '../core/models.dart';
import '../state/app_state.dart';
import '../widgets/common_widgets.dart';
import 'calibration_screen.dart';
import 'video_analysis_screen.dart';
import 'history_screen.dart';
import 'live_camera_screen.dart';
import 'analytics_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppTheme.bgGradient),
        child: SafeArea(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(context),
                const SizedBox(height: 32),
                _buildQuickStats(context),
                const SizedBox(height: 32),
                _buildMainActions(context),
                const SizedBox(height: 32),
                _buildCalibrationStatus(context),
                const SizedBox(height: 32),
                _buildRecentSessions(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ShaderMask(
              shaderCallback: (bounds) =>
                  AppTheme.primaryGradient.createShader(bounds),
              child: const Text(
                'SHUTTLE',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  letterSpacing: 4,
                  height: 1.1,
                ),
              ),
            ),
            const Text(
              'SPEED',
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w300,
                color: AppTheme.textSecondary,
                letterSpacing: 8,
                height: 1.1,
              ),
            ),
          ],
        ),
        GestureDetector(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const SettingsScreen()),
          ),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.bgCard,
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              border: Border.all(color: AppTheme.divider),
            ),
            child: const Icon(
              Icons.settings_outlined,
              color: AppTheme.textSecondary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQuickStats(BuildContext context) {
    final state = context.watch<AppState>();
    return Row(
      children: [
        Expanded(
          child: StatTile(
            label: 'Fastest',
            value: state.allTimeFastest > 0
                ? state.allTimeFastest.toStringAsFixed(0)
                : '--',
            icon: Icons.flash_on,
            valueColor: AppTheme.accent,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: StatTile(
            label: 'Average',
            value: state.averageSpeed > 0
                ? state.averageSpeed.toStringAsFixed(0)
                : '--',
            icon: Icons.speed,
            valueColor: AppTheme.primary,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: StatTile(
            label: 'Total',
            value: '${state.totalSmashesRecorded}',
            icon: Icons.sports_tennis,
            valueColor: AppTheme.success,
          ),
        ),
      ],
    );
  }

  Widget _buildMainActions(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'ANALYZE',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppTheme.textMuted,
            letterSpacing: 3,
          ),
        ),
        const SizedBox(height: 16),
        // Primary action: Analyze Video
        _ActionCard(
          icon: Icons.video_library_outlined,
          title: 'Analyze Video',
          subtitle: 'Import recorded footage for smash speed analysis',
          gradient: AppTheme.primaryGradient,
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const VideoAnalysisScreen()),
          ),
        ),
        const SizedBox(height: 12),
        // Live Camera — real-time detection
        _ActionCard(
          icon: Icons.videocam_outlined,
          title: 'Live Camera',
          subtitle: 'Real-time smash speed detection',
          gradient: AppTheme.accentGradient,
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const LiveCameraScreen()),
          ),
        ),
        const SizedBox(height: 12),
        // Analytics
        _ActionCard(
          icon: Icons.bar_chart,
          title: 'Analytics',
          subtitle: 'Speed trends, distribution & personal records',
          gradient: const LinearGradient(
            colors: [Color(0xFF6C63FF), Color(0xFF3F51B5)],
          ),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AnalyticsScreen()),
          ),
        ),
      ],
    );
  }

  Widget _buildCalibrationStatus(BuildContext context) {
    final state = context.watch<AppState>();
    return GlassCard(
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: state.isCalibrated
                  ? AppTheme.success.withValues(alpha: 0.15)
                  : AppTheme.warning.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              state.isCalibrated
                  ? Icons.check_circle_outline
                  : Icons.crop_free,
              color: state.isCalibrated ? AppTheme.success : AppTheme.warning,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  state.isCalibrated ? 'Court Calibrated' : 'Calibration Required',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  state.isCalibrated
                      ? 'Profile: ${state.calibrationProfile?.name ?? "Default"}'
                      : 'Mark court corners for accurate measurement',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppTheme.textMuted,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const CalibrationScreen()),
            ),
            child: Text(
              state.isCalibrated ? 'EDIT' : 'SETUP',
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                letterSpacing: 1,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentSessions(BuildContext context) {
    final state = context.watch<AppState>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'RECENT SESSIONS',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.textMuted,
                letterSpacing: 3,
              ),
            ),
            if (state.sessions.isNotEmpty)
              TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const HistoryScreen()),
                ),
                child: const Text('VIEW ALL'),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (state.sessions.isEmpty)
          GlassCard(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Column(
                  children: [
                    Icon(
                      Icons.sports_tennis,
                      size: 48,
                      color: AppTheme.textMuted.withValues(alpha: 0.3),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'No sessions yet',
                      style: TextStyle(color: AppTheme.textMuted),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Analyze a video to see your smash stats',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
        else
          ...state.sessions.reversed.take(3).map((session) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _SessionCard(session: session),
            );
          }),
      ],
    );
  }
}

// ─── Action Card ────────────────────────────────────────

class _ActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final LinearGradient gradient;
  final VoidCallback onTap;

  const _ActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.gradient,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      borderColor: gradient.colors.first.withValues(alpha: 0.3),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                gradient: gradient,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: AppTheme.bgDark, size: 28),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppTheme.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right,
              color: AppTheme.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Session Card ───────────────────────────────────────

class _SessionCard extends StatelessWidget {
  final SessionRecord session;

  const _SessionCard({required this.session});

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppTheme.accent.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Text(
                '${session.smashes.length}',
                style: const TextStyle(
                  fontSize: 18,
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
                  '${session.smashes.length} smash${session.smashes.length != 1 ? 'es' : ''}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
                Text(
                  _formatDate(session.date),
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.textMuted,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${session.fastestSmash.toStringAsFixed(0)} km/h',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.accent,
                ),
              ),
              const Text(
                'fastest',
                style: TextStyle(fontSize: 11, color: AppTheme.textMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${date.day}/${date.month}/${date.year}';
  }
}
