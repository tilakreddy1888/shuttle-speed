/// Calibration screen — user marks 4 court corners for homography.
library;

import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/theme.dart';
import '../state/app_state.dart';
import '../widgets/common_widgets.dart';

class CalibrationScreen extends StatefulWidget {
  const CalibrationScreen({super.key});

  @override
  State<CalibrationScreen> createState() => _CalibrationScreenState();
}

class _CalibrationScreenState extends State<CalibrationScreen> {
  final _profileNameController = TextEditingController(text: 'My Court');
  bool _calibrationDone = false;
  bool _useDemoMode = false;

  static const _cornerLabels = [
    'Top-Left',
    'Top-Right',
    'Bottom-Right',
    'Bottom-Left',
  ];

  static const _cornerColors = [
    AppTheme.primary,
    AppTheme.success,
    AppTheme.accent,
    AppTheme.warning,
  ];

  @override
  void dispose() {
    _profileNameController.dispose();
    super.dispose();
  }

  void _onCourtTap(TapDownDetails details) {
    final state = context.read<AppState>();
    if (state.calibrationCorners.length >= 4) return;

    final x = details.localPosition.dx;
    final y = details.localPosition.dy;
    state.addCalibrationCorner(Point(x, y));
  }

  void _useDemoCalibration() {
    final state = context.read<AppState>();
    state.clearCalibrationCorners();
    // Simulate 4 court corners on a standard view
    state.addCalibrationCorner(const Point(100, 50));
    state.addCalibrationCorner(const Point(400, 50));
    state.addCalibrationCorner(const Point(450, 350));
    state.addCalibrationCorner(const Point(50, 350));
    setState(() => _useDemoMode = true);
    _performCalibration();
  }

  void _performCalibration() {
    final state = context.read<AppState>();
    final success = state.performCalibration(_profileNameController.text);
    setState(() => _calibrationDone = success);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            success
                ? '✓ Court calibrated successfully!'
                : '✗ Calibration failed',
          ),
          backgroundColor: success ? AppTheme.success : AppTheme.error,
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    return Scaffold(
      backgroundColor: AppTheme.bgDark,
      appBar: AppBar(
        title: const Text('Court Calibration'),
        actions: [
          if (state.calibrationCorners.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.undo),
              onPressed: () {
                state.removeLastCorner();
                setState(() => _calibrationDone = false);
              },
              tooltip: 'Undo last corner',
            ),
          if (state.calibrationCorners.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: () {
                state.clearCalibrationCorners();
                setState(() {
                  _calibrationDone = false;
                  _useDemoMode = false;
                });
              },
              tooltip: 'Reset all corners',
            ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(gradient: AppTheme.bgGradient),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildInstructions(state),
              const SizedBox(height: 20),
              _buildCourtDiagramArea(state),
              const SizedBox(height: 20),
              _buildCornerStatus(state),
              const SizedBox(height: 20),
              _buildProfileName(),
              const SizedBox(height: 20),
              _buildActions(state),
              if (_calibrationDone) ...[
                const SizedBox(height: 20),
                _buildCalibrationResult(state),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInstructions(AppState state) {
    final step = state.calibrationCorners.length;
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: Text(
                step < 4 ? '${step + 1}' : '✓',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.primary,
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
                  step < 4
                      ? 'Tap the ${_cornerLabels[step]} corner'
                      : 'Ready to calibrate!',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
                Text(
                  step < 4
                      ? 'Mark the ${_cornerLabels[step]} corner on the court below'
                      : 'All 4 corners marked. Tap Calibrate to proceed.',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCourtDiagramArea(AppState state) {
    return GlassCard(
      borderColor: AppTheme.primary.withValues(alpha: 0.3),
      padding: EdgeInsets.zero,
      child: GestureDetector(
        onTapDown: state.calibrationCorners.length < 4
            ? _onCourtTap
            : null,
        child: SizedBox(
          height: 350,
          child: Stack(
            children: [
              // Court diagram background
              CustomPaint(
                size: const Size(double.infinity, 350),
                painter: _CourtDiagramPainter(),
              ),
              // Hint text
              if (state.calibrationCorners.isEmpty)
                const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.touch_app, size: 40,
                          color: AppTheme.primary),
                      SizedBox(height: 8),
                      Text(
                        'Tap to mark court corners',
                        style: TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Or use Quick Demo below',
                        style: TextStyle(
                          color: AppTheme.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              // Corner markers
              ...state.calibrationCorners.asMap().entries.map((entry) {
                final i = entry.key;
                final point = entry.value;
                return Positioned(
                  left: point.x - 14,
                  top: point.y - 14,
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: _cornerColors[i].withValues(alpha: 0.3),
                      shape: BoxShape.circle,
                      border:
                          Border.all(color: _cornerColors[i], width: 2.5),
                      boxShadow: [
                        BoxShadow(
                          color: _cornerColors[i].withValues(alpha: 0.4),
                          blurRadius: 8,
                        )
                      ],
                    ),
                    child: Center(
                      child: Text(
                        '${i + 1}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: _cornerColors[i],
                        ),
                      ),
                    ),
                  ),
                );
              }),
              // Lines between corners
              if (state.calibrationCorners.length >= 2)
                CustomPaint(
                  size: const Size(double.infinity, 350),
                  painter: _CornerLinePainter(
                    corners: state.calibrationCorners,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCornerStatus(AppState state) {
    return Row(
      children: List.generate(4, (i) {
        final isDone = i < state.calibrationCorners.length;
        return Expanded(
          child: Container(
            margin: EdgeInsets.only(right: i < 3 ? 8 : 0),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: isDone
                  ? _cornerColors[i].withValues(alpha: 0.15)
                  : AppTheme.bgCard,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isDone
                    ? _cornerColors[i].withValues(alpha: 0.5)
                    : AppTheme.divider,
              ),
            ),
            child: Column(
              children: [
                Icon(
                  isDone
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                  size: 16,
                  color: isDone ? _cornerColors[i] : AppTheme.textMuted,
                ),
                const SizedBox(height: 4),
                Text(
                  _cornerLabels[i],
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: isDone ? _cornerColors[i] : AppTheme.textMuted,
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }

  Widget _buildProfileName() {
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: TextField(
        controller: _profileNameController,
        style: const TextStyle(color: AppTheme.textPrimary),
        decoration: InputDecoration(
          labelText: 'Profile Name',
          labelStyle: const TextStyle(color: AppTheme.textMuted),
          prefixIcon:
              const Icon(Icons.label_outline, color: AppTheme.textMuted),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppTheme.divider),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppTheme.divider),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppTheme.primary),
          ),
          filled: true,
          fillColor: AppTheme.bgDark.withValues(alpha: 0.5),
        ),
      ),
    );
  }

  Widget _buildActions(AppState state) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: !_calibrationDone ? _useDemoCalibration : null,
                icon: const Icon(Icons.auto_fix_high, size: 18),
                label: const Text('Quick Demo'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: GradientButton(
                label: 'Calibrate',
                icon: Icons.check,
                onPressed: state.calibrationCorners.length == 4 &&
                        !_calibrationDone
                    ? _performCalibration
                    : null,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCalibrationResult(AppState state) {
    final profile = state.calibrationProfile;
    if (profile == null) return const SizedBox.shrink();

    return GlassCard(
      borderColor: AppTheme.success.withValues(alpha: 0.3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.check_circle, color: AppTheme.success),
              SizedBox(width: 10),
              Text(
                'Calibration Successful',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.success,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _infoRow('Profile', profile.name),
          _infoRow(
              'Error', '${profile.validationError.toStringAsFixed(3)} m'),
          _infoRow('Court Size', '13.4m × 6.1m (doubles)'),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: GradientButton(
              label: 'Done — Return Home',
              icon: Icons.home,
              onPressed: () => Navigator.pop(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: const TextStyle(
                  color: AppTheme.textMuted, fontSize: 13)),
          Text(value,
              style: const TextStyle(
                  color: AppTheme.textPrimary, fontSize: 13)),
        ],
      ),
    );
  }
}

/// Draws a stylized badminton court diagram.
class _CourtDiagramPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final courtPaint = Paint()
      ..color = AppTheme.primary.withValues(alpha: 0.12)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    final fillPaint = Paint()
      ..color = AppTheme.primary.withValues(alpha: 0.04)
      ..style = PaintingStyle.fill;

    // Court outline
    final margin = 40.0;
    final courtRect = Rect.fromLTRB(
      margin, margin, size.width - margin, size.height - margin,
    );
    canvas.drawRect(courtRect, fillPaint);
    canvas.drawRect(courtRect, courtPaint);

    // Center line
    final centerY = size.height / 2;
    canvas.drawLine(
      Offset(margin, centerY),
      Offset(size.width - margin, centerY),
      courtPaint,
    );

    // Service lines
    final serviceOffset = (size.height - 2 * margin) * 0.22;
    canvas.drawLine(
      Offset(margin, margin + serviceOffset),
      Offset(size.width - margin, margin + serviceOffset),
      courtPaint,
    );
    canvas.drawLine(
      Offset(margin, size.height - margin - serviceOffset),
      Offset(size.width - margin, size.height - margin - serviceOffset),
      courtPaint,
    );

    // Center service line (vertical)
    final centerX = size.width / 2;
    canvas.drawLine(
      Offset(centerX, margin + serviceOffset),
      Offset(centerX, centerY),
      courtPaint,
    );
    canvas.drawLine(
      Offset(centerX, centerY),
      Offset(centerX, size.height - margin - serviceOffset),
      courtPaint,
    );

    // Doubles sidelines (inner)
    final doublesInset = (size.width - 2 * margin) * 0.08;
    canvas.drawLine(
      Offset(margin + doublesInset, margin),
      Offset(margin + doublesInset, size.height - margin),
      Paint()
        ..color = AppTheme.primary.withValues(alpha: 0.06)
        ..strokeWidth = 1
        ..style = PaintingStyle.stroke,
    );
    canvas.drawLine(
      Offset(size.width - margin - doublesInset, margin),
      Offset(size.width - margin - doublesInset, size.height - margin),
      Paint()
        ..color = AppTheme.primary.withValues(alpha: 0.06)
        ..strokeWidth = 1
        ..style = PaintingStyle.stroke,
    );

    // Net post markers
    final netY = centerY;
    canvas.drawCircle(
      Offset(margin - 8, netY),
      4,
      Paint()..color = AppTheme.accent.withValues(alpha: 0.5),
    );
    canvas.drawCircle(
      Offset(size.width - margin + 8, netY),
      4,
      Paint()..color = AppTheme.accent.withValues(alpha: 0.5),
    );

    // Net line (dashed)
    final netPaint = Paint()
      ..color = AppTheme.accent.withValues(alpha: 0.4)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    
    for (double x = margin; x < size.width - margin; x += 8) {
      canvas.drawLine(
        Offset(x, netY),
        Offset(x + 4, netY),
        netPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Paints lines connecting the marked court corners.
class _CornerLinePainter extends CustomPainter {
  final List<Point<double>> corners;

  _CornerLinePainter({required this.corners});

  @override
  void paint(Canvas canvas, Size size) {
    if (corners.length < 2) return;

    final paint = Paint()
      ..color = AppTheme.primary.withValues(alpha: 0.7)
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;

    final path = Path();
    path.moveTo(corners.first.x, corners.first.y);
    for (int i = 1; i < corners.length; i++) {
      path.lineTo(corners[i].x, corners[i].y);
    }
    if (corners.length == 4) {
      path.close();
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_CornerLinePainter oldDelegate) => true;
}
