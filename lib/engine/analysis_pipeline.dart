/// Video analysis pipeline orchestrator.
/// Coordinates detection, tracking, and speed calculation for recorded videos.
library;

import 'dart:async';
import 'package:image/image.dart' as img;
import '../core/models.dart';
import 'shuttle_detector.dart';
import 'shuttle_tracker.dart';
import 'speed_calculator.dart';
import 'court_calibrator.dart';

/// Progress callback for video analysis.
typedef AnalysisProgressCallback = void Function(AnalysisProgress progress);

/// Current progress state of video analysis.
class AnalysisProgress {
  final int currentFrame;
  final int totalFrames;
  final String stage; // 'extracting', 'detecting', 'tracking', 'calculating'
  final double percentage;
  final SmashResult? latestResult;

  const AnalysisProgress({
    required this.currentFrame,
    required this.totalFrames,
    required this.stage,
    required this.percentage,
    this.latestResult,
  });
}

/// Orchestrates the full video analysis pipeline:
/// Frame extraction → Detection → Tracking → Impact detection → Speed calculation.
class AnalysisPipeline {
  final ShuttleDetector _detector;
  final ShuttleTracker _tracker;
  final SpeedCalculator _speedCalculator;
  // ignore: unused_field
  final CourtCalibrator _calibrator;

  bool _isRunning = false;
  bool _isCancelled = false;

  AnalysisPipeline({
    required CourtCalibrator calibrator,
    required double fps,
  })  : _calibrator = calibrator,
        _detector = ShuttleDetector(),
        _tracker = ShuttleTracker(),
        _speedCalculator = SpeedCalculator(
          calibrator: calibrator,
          fps: fps,
        );

  bool get isRunning => _isRunning;

  /// Analyze a list of pre-extracted video frames.
  ///
  /// Returns all detected smashes with their speeds.
  Future<List<SmashResult>> analyzeFrames({
    required List<img.Image> frames,
    required double fps,
    AnalysisProgressCallback? onProgress,
  }) async {
    _isRunning = true;
    _isCancelled = false;

    final results = <SmashResult>[];
    final totalFrames = frames.length;

    try {
      // Step 1: Load model
      if (!_detector.isLoaded) {
        await _detector.loadModel();
      }

      // Step 2: Process each frame
      for (int i = 0; i < totalFrames; i++) {
        if (_isCancelled) break;

        final timestamp = i / fps;

        // Detect
        onProgress?.call(AnalysisProgress(
          currentFrame: i,
          totalFrames: totalFrames,
          stage: 'detecting',
          percentage: (i / totalFrames) * 0.7, // 0-70% for detection
        ));

        final detections = await _detector.detect(
          frames[i],
          frameIndex: i,
          timestamp: timestamp,
        );

        // Track
        _tracker.update(detections);

        // Check for smash every N frames to avoid redundant computation
        if (i > 0 && i % 10 == 0) {
          final primary = _tracker.primaryTrajectory;
          if (primary != null && primary.length >= 10) {
            final smash = _speedCalculator.analyzeSmash(primary);
            if (smash != null && !_isDuplicate(smash, results)) {
              results.add(smash);
              onProgress?.call(AnalysisProgress(
                currentFrame: i,
                totalFrames: totalFrames,
                stage: 'smash_detected',
                percentage: (i / totalFrames) * 0.7,
                latestResult: smash,
              ));
            }
          }
        }
      }

      // Step 3: Final analysis pass on remaining trajectory
      final primary = _tracker.primaryTrajectory;
      if (primary != null && primary.length >= 5) {
        final smash = _speedCalculator.analyzeSmash(primary);
        if (smash != null && !_isDuplicate(smash, results)) {
          results.add(smash);
        }
      }

      onProgress?.call(AnalysisProgress(
        currentFrame: totalFrames,
        totalFrames: totalFrames,
        stage: 'complete',
        percentage: 1.0,
      ));
    } finally {
      _isRunning = false;
    }

    return results;
  }

  /// Cancel a running analysis.
  void cancel() {
    _isCancelled = true;
  }

  /// Reset the pipeline for a new analysis.
  void reset() {
    _tracker.reset();
    _isCancelled = false;
    _isRunning = false;
  }

  /// Check if a new smash result is a duplicate of existing ones.
  bool _isDuplicate(SmashResult newResult, List<SmashResult> existing) {
    for (final r in existing) {
      if ((newResult.impactFrameIndex - r.impactFrameIndex).abs() < 30) {
        return true;
      }
    }
    return false;
  }

  /// Clean up resources.
  void dispose() {
    _detector.dispose();
    reset();
  }
}
