/// State management for the ShuttleSpeed app using Provider.
/// Includes Hive persistence for sessions and calibration.
library;

import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';
import 'package:image/image.dart' as img;
import '../core/models.dart';
import '../engine/court_calibrator.dart';
import '../engine/analysis_pipeline.dart';

/// App-level state: calibration, analysis, session history with persistence.
class AppState extends ChangeNotifier {
  // ── Calibration ──────────────────────────────────────
  CalibrationProfile? _calibrationProfile;
  final CourtCalibrator _calibrator = CourtCalibrator();
  final List<Point<double>> _calibrationCorners = [];

  CalibrationProfile? get calibrationProfile => _calibrationProfile;
  CourtCalibrator get calibrator => _calibrator;
  List<Point<double>> get calibrationCorners => List.unmodifiable(_calibrationCorners);
  bool get isCalibrated => _calibrator.isCalibrated;

  void addCalibrationCorner(Point<double> point) {
    if (_calibrationCorners.length < 4) {
      _calibrationCorners.add(point);
      notifyListeners();
    }
  }

  void removeLastCorner() {
    if (_calibrationCorners.isNotEmpty) {
      _calibrationCorners.removeLast();
      notifyListeners();
    }
  }

  void clearCalibrationCorners() {
    _calibrationCorners.clear();
    notifyListeners();
  }

  bool performCalibration(String profileName) {
    if (_calibrationCorners.length != 4) return false;
    try {
      _calibrationProfile = _calibrator.calibrate(
        pixelCorners: _calibrationCorners,
        profileName: profileName,
      );
      _saveCalibration();
      notifyListeners();
      return true;
    } catch (e) {
      return false;
    }
  }

  // ── Analysis ─────────────────────────────────────────
  AnalysisPipeline? _pipeline;
  List<SmashResult> _currentResults = [];
  AnalysisProgress? _analysisProgress;
  bool _isAnalyzing = false;
  String? _currentVideoPath;

  List<SmashResult> get currentResults => List.unmodifiable(_currentResults);
  AnalysisProgress? get analysisProgress => _analysisProgress;
  bool get isAnalyzing => _isAnalyzing;
  String? get currentVideoPath => _currentVideoPath;

  Future<void> analyzeVideo({
    required List<img.Image> frames,
    required double fps,
    required String videoPath,
  }) async {
    if (!isCalibrated) {
      throw StateError('Must calibrate court before analysis.');
    }

    _isAnalyzing = true;
    _currentVideoPath = videoPath;
    _currentResults = [];
    notifyListeners();

    _pipeline = AnalysisPipeline(
      calibrator: _calibrator,
      fps: fps,
    );

    try {
      final results = await _pipeline!.analyzeFrames(
        frames: frames,
        fps: fps,
        onProgress: (progress) {
          _analysisProgress = progress;
          if (progress.latestResult != null) {
            _currentResults.add(progress.latestResult!);
          }
          notifyListeners();
        },
      );

      _currentResults = results;
    } finally {
      _isAnalyzing = false;
      notifyListeners();
    }
  }

  void cancelAnalysis() {
    _pipeline?.cancel();
    _isAnalyzing = false;
    notifyListeners();
  }

  /// Simulate video analysis with demo results for demonstration purposes.
  Future<void> simulateDemoAnalysis({
    required void Function(double progress, String stage) onProgress,
  }) async {
    _isAnalyzing = true;
    _currentResults = [];
    _currentVideoPath = 'demo_video.mp4';
    notifyListeners();

    final random = Random();
    final totalSteps = 50;

    for (int i = 0; i <= totalSteps; i++) {
      if (!_isAnalyzing) return; // cancelled
      await Future.delayed(const Duration(milliseconds: 80));
      final progress = i / totalSteps;

      String stage;
      if (progress < 0.2) {
        stage = 'Extracting frames...';
      } else if (progress < 0.6) {
        stage = 'Detecting shuttlecock...';
      } else if (progress < 0.85) {
        stage = 'Tracking trajectory...';
      } else {
        stage = 'Calculating speed...';
      }

      onProgress(progress, stage);
    }

    // Generate realistic-looking demo results
    final numSmashes = 3 + random.nextInt(3); // 3-5 smashes
    final baseSpeed = 200.0 + random.nextDouble() * 80; // 200-280 base

    for (int i = 0; i < numSmashes; i++) {
      final variation = -30 + random.nextDouble() * 60; // ±30 variation
      final initialSpeed = baseSpeed + variation;
      final peakSpeed = initialSpeed * (1.05 + random.nextDouble() * 0.1);
      final avgSpeed = initialSpeed * (0.7 + random.nextDouble() * 0.15);

      _currentResults.add(SmashResult(
        initialSpeedKmh: initialSpeed,
        peakSpeedKmh: peakSpeed,
        averageSpeedKmh: avgSpeed,
        impactFrameIndex: 120 + i * (80 + random.nextInt(40)),
        trajectoryPointCount: 15 + random.nextInt(20),
        confidence: 0.75 + random.nextDouble() * 0.2,
        analyzedAt: DateTime.now(),
        processingTime: Duration(milliseconds: 2000 + random.nextInt(1500)),
        dragCorrected: true,
      ));
    }

    // Sort by speed descending
    _currentResults.sort((a, b) => b.initialSpeedKmh.compareTo(a.initialSpeedKmh));

    _isAnalyzing = false;
    notifyListeners();
  }

  // ── Session History ──────────────────────────────────
  final List<SessionRecord> _sessions = [];

  List<SessionRecord> get sessions => List.unmodifiable(_sessions);

  void saveSession({String? notes}) {
    if (_currentResults.isEmpty) return;
    final session = SessionRecord(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      date: DateTime.now(),
      videoPath: _currentVideoPath,
      calibration: _calibrationProfile,
      smashes: List.from(_currentResults),
      notes: notes,
    );
    _sessions.add(session);
    _saveSessionToHive(session);
    notifyListeners();
  }

  // ── Hive Persistence ────────────────────────────────
  /// Load all persisted sessions and calibration from Hive.
  void loadFromStorage() {
    _loadSessions();
    _loadCalibration();
  }

  void _loadSessions() {
    try {
      final box = Hive.box('sessions');
      final keys = box.keys.toList();
      for (final key in keys) {
        final jsonStr = box.get(key) as String?;
        if (jsonStr != null) {
          final map = jsonDecode(jsonStr) as Map<String, dynamic>;
          _sessions.add(_sessionFromJson(map));
        }
      }
      notifyListeners();
    } catch (e) {
      debugPrint('[AppState] Error loading sessions: $e');
    }
  }

  void _saveSessionToHive(SessionRecord session) {
    try {
      final box = Hive.box('sessions');
      box.put(session.id, jsonEncode(_sessionToJson(session)));
    } catch (e) {
      debugPrint('[AppState] Error saving session: $e');
    }
  }

  void _saveCalibration() {
    try {
      if (_calibrationProfile != null) {
        final box = Hive.box('calibration');
        box.put('current', jsonEncode(_calibrationProfile!.toJson()));
      }
    } catch (e) {
      debugPrint('[AppState] Error saving calibration: $e');
    }
  }

  void _loadCalibration() {
    try {
      final box = Hive.box('calibration');
      final jsonStr = box.get('current') as String?;
      if (jsonStr != null) {
        final map = jsonDecode(jsonStr) as Map<String, dynamic>;
        _calibrationProfile = CalibrationProfile.fromJson(map);

        // Restore calibrator state from the profile
        if (_calibrationProfile != null) {
          _calibrationCorners.clear();
          _calibrationCorners.addAll(_calibrationProfile!.pixelCorners);
          _calibrator.calibrate(
            pixelCorners: _calibrationCorners,
            profileName: _calibrationProfile!.name,
          );
        }
      }
    } catch (e) {
      debugPrint('[AppState] Error loading calibration: $e');
    }
  }

  // JSON serialization helpers for SessionRecord
  Map<String, dynamic> _sessionToJson(SessionRecord session) {
    return {
      'id': session.id,
      'date': session.date.toIso8601String(),
      'videoPath': session.videoPath,
      'calibration': session.calibration?.toJson(),
      'smashes': session.smashes.map((s) => s.toJson()).toList(),
      'notes': session.notes,
    };
  }

  SessionRecord _sessionFromJson(Map<String, dynamic> json) {
    return SessionRecord(
      id: json['id'] as String,
      date: DateTime.parse(json['date'] as String),
      videoPath: json['videoPath'] as String?,
      calibration: json['calibration'] != null
          ? CalibrationProfile.fromJson(json['calibration'] as Map<String, dynamic>)
          : null,
      smashes: (json['smashes'] as List)
          .map((s) => SmashResult.fromJson(s as Map<String, dynamic>))
          .toList(),
      notes: json['notes'] as String?,
    );
  }

  // ── Stats ────────────────────────────────────────────
  double get allTimeFastest {
    if (_sessions.isEmpty) return 0.0;
    return _sessions.map((s) => s.fastestSmash).reduce(max);
  }

  double get averageSpeed {
    final allSmashes = _sessions.expand((s) => s.smashes).toList();
    if (allSmashes.isEmpty) return 0.0;
    return allSmashes.map((s) => s.initialSpeedKmh).reduce((a, b) => a + b) /
        allSmashes.length;
  }

  int get totalSmashesRecorded {
    return _sessions.fold(0, (sum, s) => sum + s.smashes.length);
  }

  @override
  void dispose() {
    _pipeline?.dispose();
    super.dispose();
  }
}
