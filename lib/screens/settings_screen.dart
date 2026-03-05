/// Settings screen — App preferences and configuration.
library;

import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../core/theme.dart';
import '../core/constants.dart';
import '../state/app_state.dart';
import '../widgets/common_widgets.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late Box _settingsBox;
  late bool _useKmh;
  late bool _showFpsOverlay;
  late bool _hapticFeedback;
  late bool _autoSaveSessions;
  late double _detectionSensitivity;
  late int _targetFps;

  @override
  void initState() {
    super.initState();
    _settingsBox = Hive.box('settings');
    _loadSettings();
  }

  void _loadSettings() {
    _useKmh = _settingsBox.get('useKmh', defaultValue: true) as bool;
    _showFpsOverlay = _settingsBox.get('showFpsOverlay', defaultValue: true) as bool;
    _hapticFeedback = _settingsBox.get('hapticFeedback', defaultValue: true) as bool;
    _autoSaveSessions = _settingsBox.get('autoSaveSessions', defaultValue: false) as bool;
    _detectionSensitivity = (_settingsBox.get('detectionSensitivity', defaultValue: 0.5) as num).toDouble();
    _targetFps = _settingsBox.get('targetFps', defaultValue: 30) as int;
  }

  Future<void> _saveSetting(String key, dynamic value) async {
    await _settingsBox.put(key, value);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bgDark,
      body: Container(
        decoration: const BoxDecoration(gradient: AppTheme.bgGradient),
        child: SafeArea(
          child: Column(
            children: [
              _buildAppBar(),
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildSection('Display', Icons.palette_outlined, [
                        _buildSwitchTile(
                          title: 'Speed in km/h',
                          subtitle: _useKmh ? 'Showing speed in km/h' : 'Showing speed in mph',
                          value: _useKmh,
                          onChanged: (v) {
                            setState(() => _useKmh = v);
                            _saveSetting('useKmh', v);
                          },
                        ),
                        _buildSwitchTile(
                          title: 'FPS Overlay',
                          subtitle: 'Show frame rate during live detection',
                          value: _showFpsOverlay,
                          onChanged: (v) {
                            setState(() => _showFpsOverlay = v);
                            _saveSetting('showFpsOverlay', v);
                          },
                        ),
                      ]),
                      const SizedBox(height: 24),
                      _buildSection('Detection', Icons.track_changes, [
                        _buildSliderTile(
                          title: 'Sensitivity',
                          subtitle: _detectionSensitivity < 0.3
                              ? 'Low — fewer false detections'
                              : _detectionSensitivity > 0.7
                                  ? 'High — detects more but may have false positives'
                                  : 'Medium — balanced detection',
                          value: _detectionSensitivity,
                          onChanged: (v) {
                            setState(() => _detectionSensitivity = v);
                            _saveSetting('detectionSensitivity', v);
                          },
                        ),
                        _buildDropdownTile(
                          title: 'Processing FPS',
                          subtitle: 'Higher = more accurate, uses more battery',
                          value: _targetFps,
                          items: const [15, 24, 30, 60],
                          labels: const ['15 fps', '24 fps', '30 fps', '60 fps'],
                          onChanged: (v) {
                            setState(() => _targetFps = v);
                            _saveSetting('targetFps', v);
                          },
                        ),
                      ]),
                      const SizedBox(height: 24),
                      _buildSection('General', Icons.tune, [
                        _buildSwitchTile(
                          title: 'Haptic Feedback',
                          subtitle: 'Vibrate on smash detection',
                          value: _hapticFeedback,
                          onChanged: (v) {
                            setState(() => _hapticFeedback = v);
                            _saveSetting('hapticFeedback', v);
                          },
                        ),
                        _buildSwitchTile(
                          title: 'Auto-Save Sessions',
                          subtitle: 'Automatically save after analysis',
                          value: _autoSaveSessions,
                          onChanged: (v) {
                            setState(() => _autoSaveSessions = v);
                            _saveSetting('autoSaveSessions', v);
                          },
                        ),
                      ]),
                      const SizedBox(height: 24),
                      _buildSection('Data', Icons.storage_outlined, [
                        _buildActionTile(
                          title: 'Export Data',
                          subtitle: 'Share session history as JSON',
                          icon: Icons.ios_share,
                          onTap: _exportData,
                        ),
                        _buildActionTile(
                          title: 'Clear All Sessions',
                          subtitle: 'Delete all saved session data',
                          icon: Icons.delete_outline,
                          iconColor: AppTheme.error,
                          onTap: _confirmClearSessions,
                        ),
                        _buildActionTile(
                          title: 'Reset Calibration',
                          subtitle: 'Clear court calibration profile',
                          icon: Icons.restart_alt,
                          iconColor: AppTheme.warning,
                          onTap: _confirmResetCalibration,
                        ),
                      ]),
                      const SizedBox(height: 24),
                      _buildSection('About', Icons.info_outline, [
                        _buildInfoTile('App Version', AppConstants.appVersion),
                        _buildInfoTile('Engine', 'YOLOv8-nano + IoU Tracker'),
                        _buildInfoTile('Framework', 'Flutter ${AppConstants.appVersion}'),
                      ]),
                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAppBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back, color: AppTheme.textPrimary),
            onPressed: () => Navigator.pop(context),
          ),
          const SizedBox(width: 8),
          ShaderMask(
            shaderCallback: (bounds) => AppTheme.primaryGradient.createShader(bounds),
            child: const Text(
              'SETTINGS',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                letterSpacing: 2,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSection(String title, IconData icon, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: AppTheme.primary),
            const SizedBox(width: 8),
            Text(
              title.toUpperCase(),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppTheme.primary,
                letterSpacing: 1.5,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        GlassCard(
          padding: EdgeInsets.zero,
          child: Column(children: children),
        ),
      ],
    );
  }

  Widget _buildSwitchTile({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: value,
            onChanged: onChanged,
            activeTrackColor: AppTheme.primary,
          ),
        ],
      ),
    );
  }

  Widget _buildSliderTile({
    required String title,
    required String subtitle,
    required double value,
    required ValueChanged<double> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.textPrimary,
                ),
              ),
              Text(
                '${(value * 100).toInt()}%',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
          ),
          SliderTheme(
            data: SliderThemeData(
              activeTrackColor: AppTheme.primary,
              inactiveTrackColor: AppTheme.divider,
              thumbColor: AppTheme.primary,
              overlayColor: AppTheme.primary.withValues(alpha: 0.2),
              trackHeight: 4,
            ),
            child: Slider(
              value: value,
              min: 0.1,
              max: 1.0,
              divisions: 9,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDropdownTile<T>({
    required String title,
    required String subtitle,
    required T value,
    required List<T> items,
    required List<String> labels,
    required ValueChanged<T> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: AppTheme.bgCardLight,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppTheme.divider),
            ),
            child: DropdownButton<T>(
              value: value,
              underline: const SizedBox.shrink(),
              dropdownColor: AppTheme.bgCard,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppTheme.textPrimary,
              ),
              isDense: true,
              items: List.generate(
                items.length,
                (i) => DropdownMenuItem<T>(
                  value: items[i],
                  child: Text(labels[i]),
                ),
              ),
              onChanged: (v) {
                if (v != null) onChanged(v);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionTile({
    required String title,
    required String subtitle,
    required IconData icon,
    Color? iconColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
                  ),
                ],
              ),
            ),
            Icon(icon, size: 20, color: iconColor ?? AppTheme.textSecondary),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoTile(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              color: AppTheme.textSecondary,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: AppTheme.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  // ── Actions ─────────────────────────────────────────

  void _exportData() {
    final state = context.read<AppState>();
    if (state.sessions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No sessions to export'),
          backgroundColor: AppTheme.bgCard,
        ),
      );
      return;
    }

    final buffer = StringBuffer();
    buffer.writeln('ShuttleSpeed Session Export');
    buffer.writeln('Generated: ${DateTime.now().toIso8601String()}');
    buffer.writeln('---');
    for (final session in state.sessions) {
      buffer.writeln('\nSession: ${session.date.toIso8601String()}');
      buffer.writeln('Smashes: ${session.smashes.length}');
      buffer.writeln('Fastest: ${session.fastestSmash.toStringAsFixed(1)} km/h');
      for (final smash in session.smashes) {
        buffer.writeln('  → ${smash.initialSpeedKmh.toStringAsFixed(1)} km/h '
            '(confidence: ${(smash.confidence * 100).toStringAsFixed(0)}%)');
      }
    }

    Share.share(buffer.toString());
  }

  void _confirmClearSessions() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.bgCard,
        title: const Text(
          'Clear All Sessions?',
          style: TextStyle(color: AppTheme.textPrimary),
        ),
        content: const Text(
          'This will permanently delete all saved session data. This action cannot be undone.',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: AppTheme.textMuted)),
          ),
          TextButton(
            onPressed: () {
              Hive.box('sessions').clear();
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('All sessions cleared'),
                  backgroundColor: AppTheme.bgCard,
                ),
              );
            },
            child: const Text('Delete All', style: TextStyle(color: AppTheme.error)),
          ),
        ],
      ),
    );
  }

  void _confirmResetCalibration() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.bgCard,
        title: const Text(
          'Reset Calibration?',
          style: TextStyle(color: AppTheme.textPrimary),
        ),
        content: const Text(
          'This will clear your court calibration. You will need to recalibrate before analyzing videos.',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: AppTheme.textMuted)),
          ),
          TextButton(
            onPressed: () {
              Hive.box('calibration').clear();
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Calibration reset'),
                  backgroundColor: AppTheme.bgCard,
                ),
              );
            },
            child: const Text('Reset', style: TextStyle(color: AppTheme.warning)),
          ),
        ],
      ),
    );
  }
}
