/// Video analysis screen — import and analyze recorded video for smash speeds.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import '../core/theme.dart';
import '../state/app_state.dart';
import '../widgets/common_widgets.dart';
import 'results_screen.dart';
import 'calibration_screen.dart';

class VideoAnalysisScreen extends StatefulWidget {
  const VideoAnalysisScreen({super.key});

  @override
  State<VideoAnalysisScreen> createState() => _VideoAnalysisScreenState();
}

class _VideoAnalysisScreenState extends State<VideoAnalysisScreen>
    with SingleTickerProviderStateMixin {
  String? _videoPath;
  String? _videoName;
  bool _isProcessing = false;
  double _progress = 0.0;
  String _progressStage = '';
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _pickVideo() async {
    final picker = ImagePicker();
    final picked = await picker.pickVideo(source: ImageSource.gallery);
    if (picked != null) {
      setState(() {
        _videoPath = picked.path;
        _videoName = picked.name;
      });
    }
  }

  void _useDemoVideo() {
    setState(() {
      _videoPath = 'demo_match.mp4';
      _videoName = 'Demo Match — Outdoor Badminton';
    });
  }

  Future<void> _startAnalysis() async {
    if (_videoPath == null) return;

    final state = context.read<AppState>();
    if (!state.isCalibrated) {
      _showCalibrationRequired();
      return;
    }

    setState(() {
      _isProcessing = true;
      _progress = 0.0;
      _progressStage = 'Initializing...';
    });

    await state.simulateDemoAnalysis(
      onProgress: (progress, stage) {
        if (mounted) {
          setState(() {
            _progress = progress;
            _progressStage = stage;
          });
        }
      },
    );

    setState(() => _isProcessing = false);

    if (mounted && state.currentResults.isNotEmpty) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const ResultsScreen()),
      );
    }
  }

  void _showCalibrationRequired() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        ),
        title: const Row(
          children: [
            Icon(Icons.warning_amber, color: AppTheme.warning),
            SizedBox(width: 10),
            Text('Calibration Required',
                style: TextStyle(color: AppTheme.textPrimary, fontSize: 18)),
          ],
        ),
        content: const Text(
          'You need to calibrate the court before analyzing a video. '
          'This ensures accurate speed measurements.',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('LATER'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CalibrationScreen()),
              );
            },
            child: const Text('CALIBRATE NOW'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bgDark,
      appBar: AppBar(title: const Text('Analyze Video')),
      body: Container(
        decoration: const BoxDecoration(gradient: AppTheme.bgGradient),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildVideoSelector(),
              const SizedBox(height: 24),
              if (_videoPath != null && !_isProcessing) _buildVideoInfo(),
              if (_videoPath != null && !_isProcessing)
                const SizedBox(height: 24),
              if (_isProcessing) ...[
                _buildProcessingView(),
                const SizedBox(height: 24),
              ],
              _buildTips(),
              const SizedBox(height: 24),
              _buildAnalyzeButton(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVideoSelector() {
    return GestureDetector(
      onTap: _isProcessing ? null : _pickVideo,
      child: AnimatedBuilder(
        animation: _pulseController,
        builder: (context, child) {
          final borderOpacity = _videoPath == null
              ? 0.2 + 0.3 * _pulseController.value
              : 0.3;
          return GlassCard(
            borderColor: AppTheme.primary.withValues(alpha: borderOpacity),
            child: SizedBox(
              height: 200,
              child: _videoPath == null
                  ? _buildEmptyVideoState()
                  : _buildSelectedVideoState(),
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmptyVideoState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.video_library_outlined,
              size: 36,
              color: AppTheme.primary,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Select a Video',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Import a recorded badminton video for analysis',
            style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _useDemoVideo,
            icon: const Icon(Icons.play_circle_outline, size: 18),
            label: const Text('Use Demo Video'),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedVideoState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              gradient: AppTheme.primaryGradient,
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(
              Icons.play_circle_filled,
              size: 40,
              color: AppTheme.bgDark,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            _videoName ?? 'Video selected',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton.icon(
                onPressed: _pickVideo,
                icon: const Icon(Icons.swap_horiz, size: 16),
                label: const Text('Change'),
              ),
              TextButton.icon(
                onPressed: _useDemoVideo,
                icon: const Icon(Icons.play_circle_outline, size: 16),
                label: const Text('Demo'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildVideoInfo() {
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _infoRow(Icons.videocam, 'Source', _videoName ?? 'Unknown'),
          const Divider(color: AppTheme.divider, height: 20),
          _infoRow(Icons.high_quality, 'Recommended', '240fps, 1080p'),
          const Divider(color: AppTheme.divider, height: 20),
          _infoRow(Icons.timer, 'Max Duration', '60 seconds'),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppTheme.textMuted),
        const SizedBox(width: 10),
        Text(label,
            style: const TextStyle(color: AppTheme.textMuted, fontSize: 13)),
        const Spacer(),
        Text(value,
            style: const TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w500)),
      ],
    );
  }

  Widget _buildProcessingView() {
    return GlassCard(
      borderColor: AppTheme.primary.withValues(alpha: 0.3),
      child: Column(
        children: [
          SpeedRing(speed: _progress * 300, size: 140),
          const SizedBox(height: 20),
          AnalysisProgressBar(
            progress: _progress,
            stage: _progressStage,
          ),
          const SizedBox(height: 16),
          Text(
            'Frame ${(_progress * 720).toInt()} / 720',
            style: const TextStyle(
              fontSize: 12,
              color: AppTheme.textMuted,
            ),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () {
              context.read<AppState>().cancelAnalysis();
              setState(() => _isProcessing = false);
            },
            child: const Text('CANCEL',
                style: TextStyle(color: AppTheme.error, letterSpacing: 1)),
          ),
        ],
      ),
    );
  }

  Widget _buildTips() {
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.tips_and_updates, size: 18, color: AppTheme.warning),
              SizedBox(width: 8),
              Text(
                'TIPS FOR BEST RESULTS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.warning,
                  letterSpacing: 1.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _tipItem('Record at 240fps for maximum accuracy'),
          _tipItem('Keep the full court visible in frame'),
          _tipItem('Steady camera position (use tripod if possible)'),
          _tipItem('Ensure good lighting on the court'),
        ],
      ),
    );
  }

  Widget _tipItem(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('•  ',
              style: TextStyle(color: AppTheme.textMuted, fontSize: 13)),
          Expanded(
            child: Text(text,
                style: const TextStyle(
                    color: AppTheme.textSecondary, fontSize: 13)),
          ),
        ],
      ),
    );
  }

  Widget _buildAnalyzeButton() {
    return GradientButton(
      label: _isProcessing ? 'Analyzing...' : 'Analyze Video',
      icon: _isProcessing ? null : Icons.bolt,
      isLoading: _isProcessing,
      gradient: AppTheme.accentGradient,
      onPressed: _videoPath != null && !_isProcessing ? _startAnalysis : null,
    );
  }
}
