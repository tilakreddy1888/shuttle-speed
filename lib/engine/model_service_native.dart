/// Native (Android/iOS/Desktop) implementation of model service using TFLite.
library;

import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

class PlatformModelService {
  Interpreter? _interpreter;
  bool _isLoaded = false;
  bool _loadAttempted = false;
  String? _loadError;

  dynamic get interpreter => _interpreter;
  bool get isLoaded => _isLoaded;
  bool get loadAttempted => _loadAttempted;
  String? get loadError => _loadError;
  bool get isModelAvailable => _isLoaded && _interpreter != null;

  Future<bool> loadModel({String assetPath = 'assets/models/shuttle_yolov8n.tflite'}) async {
    if (_isLoaded) return true;
    _loadAttempted = true;

    try {
      final modelData = await _loadModelFromAsset(assetPath);
      if (modelData == null) {
        _loadError = 'Model file not found at $assetPath. Running in demo mode.';
        debugPrint('[ModelService] $_loadError');
        return false;
      }

      final options = InterpreterOptions();

      try {
        if (Platform.isAndroid) {
          options.addDelegate(GpuDelegateV2());
          debugPrint('[ModelService] Android GPU delegate enabled');
        } else if (Platform.isIOS) {
          options.addDelegate(GpuDelegate());
          debugPrint('[ModelService] iOS Metal delegate enabled');
        }
      } catch (e) {
        debugPrint('[ModelService] GPU delegate not available, using CPU: $e');
      }

      options.threads = 4;
      _interpreter = Interpreter.fromBuffer(modelData, options: options);
      _isLoaded = true;
      debugPrint('[ModelService] Model loaded successfully');
      return true;
    } catch (e, stackTrace) {
      _loadError = 'Failed to load TFLite model: $e';
      debugPrint('[ModelService] $_loadError');
      debugPrint('[ModelService] $stackTrace');
      return false;
    }
  }

  Future<Uint8List?> _loadModelFromAsset(String assetPath) async {
    try {
      final data = await rootBundle.load(assetPath);
      return data.buffer.asUint8List();
    } catch (e) {
      debugPrint('[ModelService] Could not load asset $assetPath: $e');
      return null;
    }
  }

  List<int>? get inputShape {
    if (!_isLoaded || _interpreter == null) return null;
    return _interpreter!.getInputTensor(0).shape;
  }

  List<int>? get outputShape {
    if (!_isLoaded || _interpreter == null) return null;
    return _interpreter!.getOutputTensor(0).shape;
  }

  void dispose() {
    _interpreter?.close();
    _interpreter = null;
    _isLoaded = false;
    _loadAttempted = false;
    _loadError = null;
  }
}
