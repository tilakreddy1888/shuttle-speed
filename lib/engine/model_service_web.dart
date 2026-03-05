/// Web implementation of model service — always runs in demo mode.
/// TFLite FFI is not available on web platforms.
library;

import 'package:flutter/foundation.dart';

class PlatformModelService {
  bool _loadAttempted = false;

  dynamic get interpreter => null;
  bool get isLoaded => false;
  bool get loadAttempted => _loadAttempted;
  String? get loadError => 'TFLite is not available on web. Running in demo mode.';
  bool get isModelAvailable => false;

  Future<bool> loadModel({String assetPath = 'assets/models/shuttle_yolov8n.tflite'}) async {
    _loadAttempted = true;
    debugPrint('[ModelService-Web] TFLite not available on web, using demo mode.');
    return false;
  }

  List<int>? get inputShape => null;
  List<int>? get outputShape => null;

  void dispose() {
    _loadAttempted = false;
  }
}
