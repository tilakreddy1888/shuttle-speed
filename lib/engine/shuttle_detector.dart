/// YOLOv8-nano shuttlecock detector.
/// Supports real TFLite inference on native platforms, demo mode on web.
library;

import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import '../core/constants.dart';
import '../core/models.dart';
import 'model_service.dart';

/// Runs YOLOv8-nano inference on a single frame to detect shuttlecocks.
class ShuttleDetector {
  final ModelService _modelService = ModelService();
  bool _isLoaded = false;

  bool get isLoaded => _isLoaded;
  bool get isRealInferenceAvailable => _modelService.isModelAvailable;

  /// Initialize the TFLite model.
  Future<void> loadModel() async {
    final success = await _modelService.loadModel();
    _isLoaded = true; // Always true — we can fall back to demo mode
    if (!success) {
      debugPrint('[ShuttleDetector] Model not available, using demo mode');
    }
  }

  /// Pre-process a camera/video frame for YOLO inference.
  Float32List preprocess(img.Image frame) {
    final resized = img.copyResize(
      frame,
      width: DetectionConfig.modelInputSize,
      height: DetectionConfig.modelInputSize,
      interpolation: img.Interpolation.linear,
    );

    final inputSize = DetectionConfig.modelInputSize;
    final buffer = Float32List(1 * inputSize * inputSize * 3);
    int idx = 0;

    for (int y = 0; y < inputSize; y++) {
      for (int x = 0; x < inputSize; x++) {
        final pixel = resized.getPixel(x, y);
        buffer[idx++] = pixel.r / 255.0;
        buffer[idx++] = pixel.g / 255.0;
        buffer[idx++] = pixel.b / 255.0;
      }
    }
    return buffer;
  }

  /// Run detection on a single frame.
  Future<List<Detection>> detect(
    img.Image frame, {
    required int frameIndex,
    required double timestamp,
  }) async {
    if (!_isLoaded) {
      throw StateError('Model not loaded. Call loadModel() first.');
    }

    if (_modelService.isModelAvailable) {
      return _runRealInference(frame, frameIndex, timestamp);
    } else {
      return _runDemoInference(frameIndex, timestamp);
    }
  }

  /// Run actual TFLite inference on a frame (native platforms only).
  List<Detection> _runRealInference(
    img.Image frame,
    int frameIndex,
    double timestamp,
  ) {
    final interpreter = _modelService.interpreter;
    final input = preprocess(frame);

    // Get output shape for buffer allocation
    final outputShape = _modelService.outputShape!;
    final outputSize = outputShape.reduce((a, b) => a * b);
    final outputBuffer = Float32List(outputSize);

    // Run inference via dynamic call (works with any interpreter type)
    interpreter.run(
      input.buffer.asUint8List(),
      outputBuffer.buffer.asUint8List(),
    );

    // Parse and filter detections
    final rawDetections = _parseYoloOutput(
      outputBuffer, outputShape, frame.width, frame.height,
    );
    final filtered = _nonMaxSuppression(rawDetections);

    return filtered.map((raw) {
      return Detection(
        frameIndex: frameIndex,
        timestamp: timestamp,
        xCenter: raw[0],
        yCenter: raw[1],
        width: raw[2],
        height: raw[3],
        confidence: raw[4],
      );
    }).toList();
  }

  /// Parse YOLO output tensor into detection candidates.
  List<List<double>> _parseYoloOutput(
    Float32List output, List<int> shape, int imgWidth, int imgHeight,
  ) {
    final detections = <List<double>>[];
    if (shape.length == 3) {
      final numCandidates = shape[1];
      final numValues = shape[2];

      for (int i = 0; i < numCandidates; i++) {
        final offset = i * numValues;
        final objectness = numValues >= 5 ? output[offset + 4] : 1.0;
        final classScore = numValues >= 6 ? output[offset + 5] : objectness;
        final confidence = objectness * classScore;

        if (confidence > DetectionConfig.minConfidence) {
          detections.add([
            output[offset + 0], output[offset + 1],
            output[offset + 2], output[offset + 3],
            confidence,
          ]);
        }
      }
    }
    return detections;
  }

  /// Generate synthetic detections for demo mode.
  List<Detection> _runDemoInference(int frameIndex, double timestamp) {
    final random = Random(frameIndex);
    if (random.nextDouble() > 0.7) return [];

    final progress = (frameIndex % 60) / 60.0;
    final cx = 0.3 + progress * 0.4;
    final cy = 0.2 + 0.15 * sin(progress * 3.14159 * 2);

    return [
      Detection(
        frameIndex: frameIndex,
        timestamp: timestamp,
        xCenter: cx,
        yCenter: cy,
        width: 0.02 + random.nextDouble() * 0.01,
        height: 0.02 + random.nextDouble() * 0.01,
        confidence: 0.65 + random.nextDouble() * 0.3,
      ),
    ];
  }

  /// Non-maximum suppression to remove duplicate detections.
  List<List<double>> _nonMaxSuppression(List<List<double>> detections) {
    if (detections.isEmpty) return [];
    detections.sort((a, b) => b[4].compareTo(a[4]));
    final kept = <List<double>>[];
    final suppressed = List.filled(detections.length, false);

    for (int i = 0; i < detections.length; i++) {
      if (suppressed[i]) continue;
      kept.add(detections[i]);
      for (int j = i + 1; j < detections.length; j++) {
        if (suppressed[j]) continue;
        if (_iou(detections[i], detections[j]) > DetectionConfig.nmsIouThreshold) {
          suppressed[j] = true;
        }
      }
    }
    return kept;
  }

  double _iou(List<double> a, List<double> b) {
    final aLeft = a[0] - a[2] / 2, aTop = a[1] - a[3] / 2;
    final aRight = a[0] + a[2] / 2, aBottom = a[1] + a[3] / 2;
    final bLeft = b[0] - b[2] / 2, bTop = b[1] - b[3] / 2;
    final bRight = b[0] + b[2] / 2, bBottom = b[1] + b[3] / 2;

    final interLeft = max(aLeft, bLeft);
    final interTop = max(aTop, bTop);
    final interRight = min(aRight, bRight);
    final interBottom = min(aBottom, bBottom);

    if (interLeft >= interRight || interTop >= interBottom) return 0.0;

    final interArea = (interRight - interLeft) * (interBottom - interTop);
    final aArea = a[2] * a[3];
    final bArea = b[2] * b[3];
    return interArea / (aArea + bArea - interArea);
  }

  void dispose() {
    _isLoaded = false;
  }
}
