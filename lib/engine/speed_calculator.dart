/// Smash speed calculator with physics-based drag correction.
library;

import 'dart:math';
import '../core/constants.dart';
import '../core/models.dart';
import 'court_calibrator.dart';

/// Detects smash impacts and calculates shuttle speed using
/// homography-transformed coordinates and aerodynamic drag correction.
class SpeedCalculator {
  final CourtCalibrator calibrator;
  final double fps;
  final double _dt;
  final double _dragK;

  SpeedCalculator({
    required this.calibrator,
    required this.fps,
  })  : _dt = 1.0 / fps,
        _dragK = ShuttlePhysics.dragConstant;

  // ─── Core Speed Computation ──────────────────────────

  /// Compute instantaneous speed between two trajectory points.
  /// Returns speed in km/h.
  double instantaneousSpeed(TrackPoint p1, TrackPoint p2) {
    if (p1.world == null || p2.world == null) {
      throw StateError('TrackPoints must have world coordinates.');
    }

    final dx = p2.world!.x - p1.world!.x;
    final dy = p2.world!.y - p1.world!.y;
    final distance = sqrt(dx * dx + dy * dy); // meters

    final dt = p2.timestamp - p1.timestamp;
    if (dt <= 0) return 0.0;

    return (distance / dt) * AppConstants.msToKmh; // km/h
  }

  /// Compute speed profile for an entire trajectory.
  /// Returns list of (frameIndex, speed_kmh) pairs.
  List<SpeedDataPoint> computeSpeedProfile(Trajectory trajectory) {
    final points = _addWorldCoordinates(trajectory);
    final speeds = <SpeedDataPoint>[];

    for (int i = 1; i < points.length; i++) {
      final speed = instantaneousSpeed(points[i - 1], points[i]);
      speeds.add(SpeedDataPoint(
        frameIndex: points[i].frameIndex,
        timestamp: points[i].timestamp,
        speedKmh: speed,
      ));
    }
    return speeds;
  }

  // ─── Impact Detection ────────────────────────────────

  /// Detect smash impact by finding acceleration spikes in the trajectory.
  ImpactEvent? detectImpact(Trajectory trajectory) {
    final speeds = computeSpeedProfile(trajectory);
    if (speeds.length < 3) return null;

    for (int i = 1; i < speeds.length; i++) {
      final acceleration =
          (speeds[i].speedKmh - speeds[i - 1].speedKmh) / AppConstants.msToKmh / _dt;

      if (acceleration > DetectionConfig.smashAccelerationThreshold) {
        return ImpactEvent(
          impactFrameIndex: speeds[i].frameIndex,
          timestamp: speeds[i].timestamp,
          acceleration: acceleration,
          confidence: _impactConfidence(acceleration),
        );
      }
    }
    return null;
  }

  // ─── Full Smash Analysis ─────────────────────────────

  /// Run complete smash analysis on a trajectory.
  ///
  /// Returns a [SmashResult] with initial, peak, and average speeds,
  /// corrected for aerodynamic drag.
  SmashResult? analyzeSmash(Trajectory trajectory) {
    final stopwatch = Stopwatch()..start();

    final speeds = computeSpeedProfile(trajectory);
    final impact = detectImpact(trajectory);

    if (impact == null || speeds.isEmpty) return null;

    // Find post-impact speeds
    final impactIdx = speeds.indexWhere(
      (s) => s.frameIndex >= impact.impactFrameIndex,
    );
    if (impactIdx < 0) return null;

    final endIdx = min(
      impactIdx + DetectionConfig.postImpactFrameWindow,
      speeds.length,
    );
    final postImpactSpeeds = speeds.sublist(impactIdx, endIdx);

    if (postImpactSpeeds.isEmpty) return null;

    // Raw measurements
    final rawInitial = postImpactSpeeds.first.speedKmh;
    final rawPeak = postImpactSpeeds.map((s) => s.speedKmh).reduce(max);
    final rawAvg = postImpactSpeeds.map((s) => s.speedKmh).reduce((a, b) => a + b) /
        postImpactSpeeds.length;

    // Physics correction: back-calculate true launch speed
    // The first observation is typically 2 frames after actual impact
    final framesDelay = 2;
    final timeDelay = framesDelay * _dt;
    final correctedInitial = correctForDrag(rawInitial / AppConstants.msToKmh, timeDelay);

    stopwatch.stop();

    return SmashResult(
      initialSpeedKmh: _round(correctedInitial, 1),
      peakSpeedKmh: _round(rawPeak, 1),
      averageSpeedKmh: _round(rawAvg, 1),
      impactFrameIndex: impact.impactFrameIndex,
      trajectoryPointCount: trajectory.length,
      confidence: _overallConfidence(postImpactSpeeds),
      analyzedAt: DateTime.now(),
      processingTime: stopwatch.elapsed,
      dragCorrected: true,
    );
  }

  // ─── Drag Correction ─────────────────────────────────

  /// Apply exponential drag model to recover true launch speed.
  ///
  /// Model: v(t) = v₀ / (1 + k·v₀·t)
  /// Inverse: v₀ = v_obs / (1 − k·v_obs·t)
  ///
  /// Returns corrected speed in km/h.
  double correctForDrag(double observedSpeedMs, double timeSinceImpact) {
    final denominator = 1.0 - _dragK * observedSpeedMs * timeSinceImpact;
    if (denominator <= 0.05) {
      // Guard: shuttle has decelerated too much for model to be reliable
      return observedSpeedMs * AppConstants.msToKmh;
    }
    final v0 = observedSpeedMs / denominator;
    return v0 * AppConstants.msToKmh;
  }

  /// Predict speed at time t given initial speed v₀.
  double predictSpeedAtTime(double v0Ms, double t) {
    return v0Ms / (1.0 + _dragK * v0Ms * t);
  }

  // ─── World Coordinate Mapping ────────────────────────

  /// Add world coordinates to trajectory points using calibrator.
  List<TrackPoint> _addWorldCoordinates(Trajectory trajectory) {
    if (!calibrator.isCalibrated) {
      throw StateError('Court calibration required before speed calculation.');
    }

    return trajectory.points.map((p) {
      final world = calibrator.pixelToWorld(p.pixel.x, p.pixel.y);
      return p.withWorld(world);
    }).toList();
  }

  // ─── Confidence Scoring ──────────────────────────────

  /// Impact confidence based on acceleration magnitude.
  double _impactConfidence(double acceleration) {
    // Higher acceleration → higher confidence (capped at 1.0)
    final normalized = acceleration / 2000.0; // 2000 m/s² → 1.0
    return min(normalized + 0.3, 1.0);
  }

  /// Overall confidence based on speed profile monotonicity.
  /// Post-impact speeds should monotonically decrease (deceleration).
  double _overallConfidence(List<SpeedDataPoint> speeds) {
    if (speeds.length < 3) return 0.5;

    int decelCount = 0;
    for (int i = 1; i < speeds.length; i++) {
      if (speeds[i].speedKmh < speeds[i - 1].speedKmh) decelCount++;
    }
    final ratio = decelCount / (speeds.length - 1);
    return min(ratio + 0.1, 1.0);
  }

  double _round(double value, int places) {
    final mod = pow(10.0, places);
    return (value * mod).roundToDouble() / mod;
  }
}

/// A single speed measurement at a point in time.
class SpeedDataPoint {
  final int frameIndex;
  final double timestamp;
  final double speedKmh;

  const SpeedDataPoint({
    required this.frameIndex,
    required this.timestamp,
    required this.speedKmh,
  });
}
