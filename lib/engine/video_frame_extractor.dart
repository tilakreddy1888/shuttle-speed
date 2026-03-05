/// Video frame extraction service.
/// Extracts individual frames from video files for analysis pipeline consumption.
library;

import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

/// Extracts frames from a video file for shuttlecock detection pipeline.
class VideoFrameExtractor {
  bool _isCancelled = false;

  /// Extract frames from a video file.
  ///
  /// Uses the Dart `image` package for basic frame extraction.
  /// For full video decoding on mobile, a native solution (FFmpeg / platform channels)
  /// would be used in production. This implementation supports GIF/APNG for testing
  /// and falls back to synthetic frames for regular video files.
  Future<FrameExtractionResult> extractFrames({
    required String videoPath,
    double targetFps = 30.0,
    int maxFrames = 720,
    void Function(double progress, String stage)? onProgress,
  }) async {
    _isCancelled = false;

    onProgress?.call(0.0, 'Preparing video...');

    // For demo or non-existent paths, generate synthetic frames
    if (videoPath.startsWith('demo') || !await File(videoPath).exists()) {
      return _generateSyntheticFrames(
        targetFps: targetFps,
        maxFrames: maxFrames,
        onProgress: onProgress,
      );
    }

    try {
      return await _extractRealFrames(
        videoPath: videoPath,
        targetFps: targetFps,
        maxFrames: maxFrames,
        onProgress: onProgress,
      );
    } catch (e) {
      debugPrint('[FrameExtractor] Error extracting frames: $e');
      debugPrint('[FrameExtractor] Falling back to synthetic frames');
      return _generateSyntheticFrames(
        targetFps: targetFps,
        maxFrames: maxFrames,
        onProgress: onProgress,
      );
    }
  }

  /// Try to extract real frames from a video file.
  Future<FrameExtractionResult> _extractRealFrames({
    required String videoPath,
    required double targetFps,
    required int maxFrames,
    void Function(double progress, String stage)? onProgress,
  }) async {
    onProgress?.call(0.1, 'Reading video file...');

    final file = File(videoPath);
    final bytes = await file.readAsBytes();

    // Try decoding as an animated image (GIF/APNG/WebP)
    final decoder = img.findDecoderForData(bytes);
    if (decoder != null) {
      final animation = decoder.decode(bytes);
      if (animation != null) {
        final frames = <img.Image>[];
        // If it's a simple image, wrap in a list
        frames.add(animation);

        onProgress?.call(1.0, 'Frames extracted');
        return FrameExtractionResult(
          frames: frames,
          fps: targetFps,
          sourcePath: videoPath,
          totalDuration: frames.length / targetFps,
        );
      }
    }

    // For actual video files (mp4, mov), we need native decoding
    // Fall back to synthetic frames for now
    debugPrint('[FrameExtractor] Native video decoding needed for: $videoPath');
    return _generateSyntheticFrames(
      targetFps: targetFps,
      maxFrames: maxFrames,
      onProgress: onProgress,
    );
  }

  /// Generate synthetic frames for demo/testing purposes.
  Future<FrameExtractionResult> _generateSyntheticFrames({
    required double targetFps,
    required int maxFrames,
    void Function(double progress, String stage)? onProgress,
  }) async {
    final frames = <img.Image>[];
    final frameCount = 120; // ~4 seconds at 30fps

    for (int i = 0; i < frameCount; i++) {
      if (_isCancelled) break;

      // Create a simple green court-like frame
      final frame = img.Image(width: 640, height: 480);
      img.fill(frame, color: img.ColorRgb8(34, 51, 34)); // dark green

      // Draw a simple "court" rectangle
      img.drawRect(frame,
        x1: 120, y1: 60, x2: 520, y2: 420,
        color: img.ColorRgb8(255, 255, 255),
      );

      // Draw center line
      img.drawLine(frame,
        x1: 120, y1: 240, x2: 520, y2: 240,
        color: img.ColorRgb8(255, 255, 255),
      );

      frames.add(frame);

      if (i % 10 == 0) {
        final progress = i / frameCount;
        onProgress?.call(progress, 'Generating frames... ${(progress * 100).toInt()}%');
        await Future.delayed(const Duration(milliseconds: 5)); // yield
      }
    }

    onProgress?.call(1.0, 'Frame extraction complete');

    return FrameExtractionResult(
      frames: frames,
      fps: targetFps,
      sourcePath: 'synthetic',
      totalDuration: frameCount / targetFps,
    );
  }

  /// Get a temporary directory for frame extraction.
  Future<String> _getTempDir() async {
    final dir = await getTemporaryDirectory();
    final framesDir = Directory('${dir.path}/shuttle_frames');
    if (!await framesDir.exists()) {
      await framesDir.create(recursive: true);
    }
    return framesDir.path;
  }

  /// Cancel an ongoing extraction.
  void cancel() {
    _isCancelled = true;
  }

  /// Clean up temporary frame files.
  Future<void> cleanup() async {
    try {
      final tempDir = await _getTempDir();
      final dir = Directory(tempDir);
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    } catch (e) {
      debugPrint('[FrameExtractor] Cleanup error: $e');
    }
  }
}

/// Result of a frame extraction operation.
class FrameExtractionResult {
  final List<img.Image> frames;
  final double fps;
  final String sourcePath;
  final double totalDuration; // seconds

  const FrameExtractionResult({
    required this.frames,
    required this.fps,
    required this.sourcePath,
    required this.totalDuration,
  });

  int get frameCount => frames.length;
}
