/// Data models for shuttle tracking, detection, and speed analysis.
library;

import 'dart:math';

// ─── Detection ───────────────────────────────────────────

/// A single YOLO detection result for one frame.
class Detection {
  final int frameIndex;
  final double timestamp; // seconds from video start
  final double xCenter;   // normalized 0..1
  final double yCenter;
  final double width;
  final double height;
  final double confidence;

  const Detection({
    required this.frameIndex,
    required this.timestamp,
    required this.xCenter,
    required this.yCenter,
    required this.width,
    required this.height,
    required this.confidence,
  });

  /// Pixel-space center given image dimensions.
  Point<double> centerPixel(int imgWidth, int imgHeight) {
    return Point(xCenter * imgWidth, yCenter * imgHeight);
  }

  /// Bounding box as [left, top, right, bottom] in pixel coords.
  List<double> bboxPixel(int imgWidth, int imgHeight) {
    final cx = xCenter * imgWidth;
    final cy = yCenter * imgHeight;
    final w = width * imgWidth;
    final h = height * imgHeight;
    return [cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2];
  }
}

// ─── Track Point ─────────────────────────────────────────

/// A single point in a shuttle's tracked trajectory.
class TrackPoint {
  final int frameIndex;
  final double timestamp;
  final Point<double> pixel;   // pixel coordinates
  final Point<double>? world;  // real-world meters (null if uncalibrated)

  const TrackPoint({
    required this.frameIndex,
    required this.timestamp,
    required this.pixel,
    this.world,
  });

  TrackPoint withWorld(Point<double> worldPoint) {
    return TrackPoint(
      frameIndex: frameIndex,
      timestamp: timestamp,
      pixel: pixel,
      world: worldPoint,
    );
  }
}

// ─── Trajectory ──────────────────────────────────────────

/// Complete shuttle trajectory over multiple frames.
class Trajectory {
  final List<TrackPoint> points;
  final int trackId;

  Trajectory({required this.points, required this.trackId});

  bool get isEmpty => points.isEmpty;
  int get length => points.length;

  TrackPoint operator [](int index) => points[index];

  void add(TrackPoint point) => points.add(point);

  /// Duration of the trajectory in seconds.
  double get duration =>
      points.length < 2 ? 0.0 : points.last.timestamp - points.first.timestamp;
}

// ─── Impact Event ────────────────────────────────────────

/// Detected smash impact event.
class ImpactEvent {
  final int impactFrameIndex;
  final double timestamp;
  final double acceleration; // m/s²
  final bool audioConfirmed;
  final double confidence;

  const ImpactEvent({
    required this.impactFrameIndex,
    required this.timestamp,
    required this.acceleration,
    this.audioConfirmed = false,
    required this.confidence,
  });
}

// ─── Smash Result ────────────────────────────────────────

/// Complete smash speed analysis result.
class SmashResult {
  final double initialSpeedKmh;
  final double peakSpeedKmh;
  final double averageSpeedKmh;
  final int impactFrameIndex;
  final int trajectoryPointCount;
  final double confidence;
  final DateTime analyzedAt;
  final Duration processingTime;
  final bool dragCorrected;

  const SmashResult({
    required this.initialSpeedKmh,
    required this.peakSpeedKmh,
    required this.averageSpeedKmh,
    required this.impactFrameIndex,
    required this.trajectoryPointCount,
    required this.confidence,
    required this.analyzedAt,
    required this.processingTime,
    this.dragCorrected = false,
  });

  Map<String, dynamic> toJson() => {
        'initial_speed_kmh': initialSpeedKmh,
        'peak_speed_kmh': peakSpeedKmh,
        'average_speed_kmh': averageSpeedKmh,
        'impact_frame': impactFrameIndex,
        'trajectory_points': trajectoryPointCount,
        'confidence': confidence,
        'analyzed_at': analyzedAt.toIso8601String(),
        'processing_ms': processingTime.inMilliseconds,
        'drag_corrected': dragCorrected,
      };

  factory SmashResult.fromJson(Map<String, dynamic> json) {
    return SmashResult(
      initialSpeedKmh: (json['initial_speed_kmh'] as num).toDouble(),
      peakSpeedKmh: (json['peak_speed_kmh'] as num).toDouble(),
      averageSpeedKmh: (json['average_speed_kmh'] as num).toDouble(),
      impactFrameIndex: json['impact_frame'] as int,
      trajectoryPointCount: json['trajectory_points'] as int,
      confidence: (json['confidence'] as num).toDouble(),
      analyzedAt: DateTime.parse(json['analyzed_at'] as String),
      processingTime:
          Duration(milliseconds: json['processing_ms'] as int),
      dragCorrected: json['drag_corrected'] as bool? ?? false,
    );
  }
}

// ─── Calibration Profile ─────────────────────────────────

/// Stored court calibration data.
class CalibrationProfile {
  final String id;
  final String name;
  final List<Point<double>> pixelCorners; // 4 court corners in pixel space
  final List<Point<double>> worldCorners; // corresponding real-world coords
  final List<double> homographyMatrix;    // flattened 3x3 matrix
  final DateTime createdAt;
  final double validationError;           // meters

  const CalibrationProfile({
    required this.id,
    required this.name,
    required this.pixelCorners,
    required this.worldCorners,
    required this.homographyMatrix,
    required this.createdAt,
    required this.validationError,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'pixel_corners':
            pixelCorners.map((p) => [p.x, p.y]).toList(),
        'world_corners':
            worldCorners.map((p) => [p.x, p.y]).toList(),
        'homography': homographyMatrix,
        'created_at': createdAt.toIso8601String(),
        'validation_error': validationError,
      };

  factory CalibrationProfile.fromJson(Map<String, dynamic> json) {
    return CalibrationProfile(
      id: json['id'] as String,
      name: json['name'] as String,
      pixelCorners: (json['pixel_corners'] as List)
          .map((p) => Point<double>((p[0] as num).toDouble(), (p[1] as num).toDouble()))
          .toList(),
      worldCorners: (json['world_corners'] as List)
          .map((p) => Point<double>((p[0] as num).toDouble(), (p[1] as num).toDouble()))
          .toList(),
      homographyMatrix: (json['homography'] as List)
          .map((e) => (e as num).toDouble())
          .toList(),
      createdAt: DateTime.parse(json['created_at'] as String),
      validationError: (json['validation_error'] as num).toDouble(),
    );
  }
}

// ─── Session Record ──────────────────────────────────────

/// A recorded analysis session with multiple smashes.
class SessionRecord {
  final String id;
  final DateTime date;
  final String? videoPath;
  final CalibrationProfile? calibration;
  final List<SmashResult> smashes;
  final String? notes;

  const SessionRecord({
    required this.id,
    required this.date,
    this.videoPath,
    this.calibration,
    required this.smashes,
    this.notes,
  });

  double get fastestSmash =>
      smashes.isEmpty ? 0.0 : smashes.map((s) => s.peakSpeedKmh).reduce(max);

  double get averageSmash =>
      smashes.isEmpty
          ? 0.0
          : smashes.map((s) => s.initialSpeedKmh).reduce((a, b) => a + b) /
              smashes.length;
}
