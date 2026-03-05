/// TFLite model lifecycle management service.
/// Handles loading, GPU delegate setup, and graceful fallback when model is absent.
/// On web, always runs in demo mode (TFLite FFI is not available).
library;

// Conditional TFLite import — only available on native platforms
import 'model_service_native.dart'
    if (dart.library.js_interop) 'model_service_web.dart' as platform;

/// Manages YOLOv8-nano TFLite model loading and lifecycle.
class ModelService {
  static final ModelService _instance = ModelService._();
  factory ModelService() => _instance;
  ModelService._();

  final platform.PlatformModelService _platform = platform.PlatformModelService();

  bool get isLoaded => _platform.isLoaded;
  bool get loadAttempted => _platform.loadAttempted;
  String? get loadError => _platform.loadError;
  bool get isModelAvailable => _platform.isModelAvailable;

  /// Get the interpreter (null on web).
  dynamic get interpreter => _platform.interpreter;

  /// Load the YOLOv8-nano model from assets.
  Future<bool> loadModel({String assetPath = 'assets/models/shuttle_yolov8n.tflite'}) async {
    return _platform.loadModel(assetPath: assetPath);
  }

  /// Get model input shape [batch, height, width, channels].
  List<int>? get inputShape => _platform.inputShape;

  /// Get model output shape.
  List<int>? get outputShape => _platform.outputShape;

  /// Release model resources.
  void dispose() {
    _platform.dispose();
  }
}
