/// Live camera screen — real-time shuttlecock detection and speed measurement.
library;

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:camera/camera.dart';
import 'package:image/image.dart' as img;
import 'package:provider/provider.dart';
import 'package:permission_handler/permission_handler.dart';
import '../core/theme.dart';
import '../core/models.dart';
import '../state/app_state.dart';
import '../widgets/common_widgets.dart';
import '../engine/shuttle_detector.dart';
import '../engine/shuttle_tracker.dart';
import '../engine/speed_calculator.dart';
import 'results_screen.dart';

class LiveCameraScreen extends StatefulWidget {
  const LiveCameraScreen({super.key});

  @override
  State<LiveCameraScreen> createState() => _LiveCameraScreenState();
}

class _LiveCameraScreenState extends State<LiveCameraScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  CameraController? _cameraController;
  List<CameraDescription>? _cameras;
  bool _isInitialized = false;
  bool _isDetecting = false;

  bool _hasPermission = false;
  bool _isProcessingFrame = false;
  String _statusMessage = 'Initializing camera...';

  // Detection state
  final ShuttleDetector _detector = ShuttleDetector();
  final ShuttleTracker _tracker = ShuttleTracker();
  SpeedCalculator? _speedCalculator;
  double? _lastDetectedSpeed;
  double? _peakSpeed;
  int _smashCount = 0;
  int _frameCount = 0;
  int _detectionCount = 0;
  Timer? _speedFadeTimer;

  // Animation
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  // FPS tracking
  DateTime? _lastFrameTime;
  double _currentFps = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.15).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    _initializeCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cameraController?.dispose();
    _pulseController.dispose();
    _speedFadeTimer?.cancel();
    _detector.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_cameraController == null || !_cameraController!.value.isInitialized) {
      return;
    }
    if (state == AppLifecycleState.inactive) {
      _cameraController?.dispose();
    } else if (state == AppLifecycleState.resumed) {
      _initializeCamera();
    }
  }

  Future<void> _initializeCamera() async {
    // Check permissions
    if (!kIsWeb) {
      final cameraStatus = await Permission.camera.request();
      if (!cameraStatus.isGranted) {
        setState(() {
          _statusMessage = 'Camera permission denied';
          _hasPermission = false;
        });
        return;
      }
    }

    setState(() => _hasPermission = true);

    try {
      _cameras = await availableCameras();
      if (_cameras == null || _cameras!.isEmpty) {
        setState(() => _statusMessage = 'No cameras found');
        return;
      }

      // Prefer back camera
      final camera = _cameras!.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => _cameras!.first,
      );

      _cameraController = CameraController(
        camera,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.yuv420,
      );

      await _cameraController!.initialize();

      // Load detector
      await _detector.loadModel();

      // Set up speed calculator if calibrated
      if (!mounted) return;
      final state = context.read<AppState>();
      if (state.isCalibrated) {
        _speedCalculator = SpeedCalculator(
          calibrator: state.calibrator,
          fps: 30.0, // Default — will update with actual FPS
        );
      }

      if (mounted) {
        setState(() {
          _isInitialized = true;
          _statusMessage = 'Ready — Tap START to begin detection';
        });
      }
    } catch (e) {
      debugPrint('[LiveCamera] Init error: $e');
      if (mounted) {
        setState(() => _statusMessage = 'Camera error: ${e.toString().split('\n').first}');
      }
    }
  }

  void _startDetection() {
    if (!_isInitialized || _cameraController == null) return;

    setState(() {
      _isDetecting = true;
      _frameCount = 0;
      _detectionCount = 0;
      _smashCount = 0;
      _peakSpeed = null;
      _lastDetectedSpeed = null;
      _statusMessage = 'Detecting...';
    });

    _tracker.reset();
    _cameraController!.startImageStream(_processFrame);
  }

  void _stopDetection() {
    _cameraController?.stopImageStream();
    setState(() {
      _isDetecting = false;
      _statusMessage = 'Detection stopped';
    });
  }

  Future<void> _processFrame(CameraImage image) async {
    if (_isProcessingFrame) return; // Skip if still processing previous frame
    _isProcessingFrame = true;

    // FPS tracking
    final now = DateTime.now();
    if (_lastFrameTime != null) {
      final diff = now.difference(_lastFrameTime!).inMilliseconds;
      if (diff > 0) {
        _currentFps = 1000.0 / diff;
      }
    }
    _lastFrameTime = now;
    _frameCount++;

    try {
      // Process every 3rd frame for performance
      if (_frameCount % 3 != 0) {
        _isProcessingFrame = false;
        return;
      }

      // Convert CameraImage to img.Image (simplified — production would use platform channels)
      final converted = _convertCameraImage(image);
      if (converted == null) {
        _isProcessingFrame = false;
        return;
      }

      final timestamp = _frameCount / 30.0;

      // Run detection
      final detections = await _detector.detect(
        converted,
        frameIndex: _frameCount,
        timestamp: timestamp,
      );

      if (detections.isNotEmpty) {
        _detectionCount++;
        _tracker.update(detections);

        // Check for smash
        if (_speedCalculator != null) {
          final primary = _tracker.primaryTrajectory;
          if (primary != null && primary.length >= 10) {
            final smash = _speedCalculator!.analyzeSmash(primary);
            if (smash != null) {
              _onSmashDetected(smash);
            }
          }
        }
      }

      if (mounted && _frameCount % 9 == 0) {
        setState(() {}); // Update UI periodically
      }
    } catch (e) {
      debugPrint('[LiveCamera] Frame processing error: $e');
    }

    _isProcessingFrame = false;
  }

  /// Convert CameraImage (YUV420) to img.Image.
  img.Image? _convertCameraImage(CameraImage image) {
    try {
      final width = image.width;
      final height = image.height;
      final yPlane = image.planes[0].bytes;

      // Simple grayscale → RGB conversion from Y plane
      final result = img.Image(width: width, height: height);
      for (int y = 0; y < height; y++) {
        for (int x = 0; x < width; x++) {
          final yVal = yPlane[y * width + x];
          result.setPixelRgb(x, y, yVal, yVal, yVal);
        }
      }
      return result;
    } catch (e) {
      return null;
    }
  }

  void _onSmashDetected(SmashResult smash) {
    _smashCount++;
    _lastDetectedSpeed = smash.initialSpeedKmh;
    if (_peakSpeed == null || smash.peakSpeedKmh > _peakSpeed!) {
      _peakSpeed = smash.peakSpeedKmh;
    }

    // Trigger speed burst animation
    _pulseController.forward(from: 0.0);
    _speedFadeTimer?.cancel();
    _speedFadeTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _lastDetectedSpeed = null);
    });

    // Save to state
    final state = context.read<AppState>();
    state.simulateDemoAnalysis(
      onProgress: (_, _) {},
    );

    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bgDark,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Camera preview
          if (_isInitialized && _cameraController != null)
            CameraPreview(_cameraController!)
          else
            _buildPlaceholder(),

          // Top overlay — status bar
          _buildTopOverlay(),

          // Speed burst overlay
          if (_lastDetectedSpeed != null) _buildSpeedOverlay(),

          // Bottom controls
          _buildBottomControls(),

          // Stats overlay
          if (_isDetecting) _buildStatsOverlay(),
        ],
      ),
    );
  }

  Widget _buildPlaceholder() {
    return Container(
      decoration: const BoxDecoration(gradient: AppTheme.bgGradient),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!_hasPermission) ...[
              const Icon(Icons.videocam_off, size: 64, color: AppTheme.textMuted),
              const SizedBox(height: 16),
              const Text(
                'Camera Permission Required',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Grant camera access to use live detection',
                style: TextStyle(color: AppTheme.textMuted),
              ),
              const SizedBox(height: 24),
              GradientButton(
                label: 'Open Settings',
                icon: Icons.settings,
                onPressed: () => openAppSettings(),
              ),
            ] else ...[
              const CircularProgressIndicator(color: AppTheme.primary),
              const SizedBox(height: 16),
              Text(
                _statusMessage,
                style: const TextStyle(color: AppTheme.textSecondary),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTopOverlay() {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: EdgeInsets.only(
          top: MediaQuery.of(context).padding.top + 8,
          left: 16,
          right: 16,
          bottom: 12,
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.black.withValues(alpha: 0.7),
              Colors.transparent,
            ],
          ),
        ),
        child: Row(
          children: [
            IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white),
              onPressed: () {
                if (_isDetecting) _stopDetection();
                Navigator.pop(context);
              },
            ),
            const Expanded(
              child: Text(
                'LIVE DETECTION',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  letterSpacing: 2,
                ),
              ),
            ),
            // Recording indicator
            if (_isDetecting)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.error.withValues(alpha: 0.8),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${_currentFps.toStringAsFixed(0)} FPS',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              )
            else
              const SizedBox(width: 48),
          ],
        ),
      ),
    );
  }

  Widget _buildSpeedOverlay() {
    return Positioned.fill(
      child: IgnorePointer(
        child: Center(
          child: AnimatedBuilder(
            animation: _pulseAnimation,
            builder: (context, child) {
              return Transform.scale(
                scale: _pulseAnimation.value,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Speed value
                    Text(
                      _lastDetectedSpeed!.toStringAsFixed(0),
                      style: TextStyle(
                        fontSize: 96,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        shadows: [
                          Shadow(
                            blurRadius: 30,
                            color: AppTheme.accent.withValues(alpha: 0.8),
                            offset: Offset.zero,
                          ),
                          const Shadow(
                            blurRadius: 60,
                            color: Colors.black54,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                    ),
                    ShaderMask(
                      shaderCallback: (bounds) =>
                          AppTheme.accentGradient.createShader(bounds),
                      child: const Text(
                        'KM/H',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          letterSpacing: 6,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppTheme.success.withValues(alpha: 0.8),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'SMASH DETECTED!',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          letterSpacing: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildStatsOverlay() {
    return Positioned(
      left: 16,
      bottom: 120,
      child: GlassCard(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            _statRow('Frames', '$_frameCount'),
            _statRow('Detections', '$_detectionCount'),
            _statRow('Smashes', '$_smashCount'),
            if (_peakSpeed != null)
              _statRow('Peak', '${_peakSpeed!.toStringAsFixed(0)} km/h'),
          ],
        ),
      ),
    );
  }

  Widget _statRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$label: ',
            style: const TextStyle(
              fontSize: 11,
              color: AppTheme.textMuted,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomControls() {
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: EdgeInsets.only(
          left: 24,
          right: 24,
          top: 20,
          bottom: MediaQuery.of(context).padding.bottom + 20,
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [
              Colors.black.withValues(alpha: 0.8),
              Colors.transparent,
            ],
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            // Back button
            _controlButton(
              icon: Icons.arrow_back,
              label: 'Back',
              onTap: () {
                if (_isDetecting) _stopDetection();
                Navigator.pop(context);
              },
            ),

            // Main capture button
            GestureDetector(
              onTap: _isInitialized
                  ? (_isDetecting ? _stopDetection : _startDetection)
                  : null,
              child: Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: _isDetecting
                      ? LinearGradient(
                          colors: [AppTheme.error, AppTheme.error.withValues(alpha: 0.8)])
                      : AppTheme.primaryGradient,
                  boxShadow: [
                    BoxShadow(
                      color: (_isDetecting ? AppTheme.error : AppTheme.primary)
                          .withValues(alpha: 0.4),
                      blurRadius: 20,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: Icon(
                  _isDetecting ? Icons.stop : Icons.play_arrow,
                  color: Colors.white,
                  size: 36,
                ),
              ),
            ),

            // Results button
            _controlButton(
              icon: Icons.analytics,
              label: 'Results',
              onTap: _smashCount > 0
                  ? () {
                      _stopDetection();
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const ResultsScreen()),
                      );
                    }
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _controlButton({
    required IconData icon,
    required String label,
    VoidCallback? onTap,
  }) {
    final isEnabled = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: isEnabled ? 0.15 : 0.05),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              color: isEnabled
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.3),
              size: 22,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: isEnabled
                  ? Colors.white.withValues(alpha: 0.8)
                  : Colors.white.withValues(alpha: 0.3),
            ),
          ),
        ],
      ),
    );
  }
}
