/// Session history screen — view all past analysis sessions.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/theme.dart';
import '../core/models.dart';
import '../state/app_state.dart';
import '../widgets/common_widgets.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final sessions = state.sessions.reversed.toList();

    return Scaffold(
      backgroundColor: AppTheme.bgDark,
      appBar: AppBar(title: const Text('History')),
      body: Container(
        decoration: const BoxDecoration(gradient: AppTheme.bgGradient),
        child: sessions.isEmpty
            ? _buildEmpty()
            : _buildSessionList(sessions, state),
      ),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.history,
            size: 64,
            color: AppTheme.textMuted.withValues(alpha: 0.3),
          ),
          const SizedBox(height: 16),
          const Text(
            'No sessions yet',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Analyze some videos to build your history',
            style: TextStyle(color: AppTheme.textMuted),
          ),
        ],
      ),
    );
  }

  Widget _buildSessionList(List<SessionRecord> sessions, AppState state) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Summary stats
          _buildSummaryStats(state),
          const SizedBox(height: 24),
          const Text(
            'ALL SESSIONS',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppTheme.textMuted,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 12),
          ...sessions.map((session) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _SessionDetailCard(session: session),
              )),
        ],
      ),
    );
  }

  Widget _buildSummaryStats(AppState state) {
    return Row(
      children: [
        Expanded(
          child: StatTile(
            label: 'Sessions',
            value: '${state.sessions.length}',
            icon: Icons.folder,
            valueColor: AppTheme.primary,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: StatTile(
            label: 'Fastest Ever',
            value: state.allTimeFastest > 0
                ? state.allTimeFastest.toStringAsFixed(0)
                : '--',
            icon: Icons.emoji_events,
            valueColor: AppTheme.accent,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: StatTile(
            label: 'Total Smashes',
            value: '${state.totalSmashesRecorded}',
            icon: Icons.sports_tennis,
            valueColor: AppTheme.success,
          ),
        ),
      ],
    );
  }
}

class _SessionDetailCard extends StatelessWidget {
  final SessionRecord session;

  const _SessionDetailCard({required this.session});

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: AppTheme.primaryGradient,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.sports_tennis,
                    color: AppTheme.bgDark, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _formatDate(session.date),
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    Text(
                      '${session.smashes.length} smash${session.smashes.length != 1 ? 'es' : ''} detected',
                      style: const TextStyle(
                        fontSize: 13,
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
                    session.fastestSmash.toStringAsFixed(0),
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.accent,
                    ),
                  ),
                  const Text(
                    'km/h peak',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.textMuted,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (session.smashes.length > 1) ...[
            const SizedBox(height: 14),
            const Divider(color: AppTheme.divider),
            const SizedBox(height: 10),
            // Mini speed list
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: session.smashes.map((smash) {
                return Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppTheme.bgDark.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppTheme.divider),
                  ),
                  child: Text(
                    '${smash.initialSpeedKmh.toStringAsFixed(0)} km/h',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
          if (session.notes != null && session.notes!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              session.notes!,
              style: const TextStyle(
                fontSize: 13,
                color: AppTheme.textMuted,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    final months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inDays == 0) return 'Today, ${_time(date)}';
    if (diff.inDays == 1) return 'Yesterday, ${_time(date)}';
    return '${date.day} ${months[date.month - 1]} ${date.year}, ${_time(date)}';
  }

  String _time(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}
