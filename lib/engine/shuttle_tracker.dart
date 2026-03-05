/// IoU-based shuttle tracker for MVP (simplified ByteTrack).
/// Associates detections across frames using intersection-over-union matching.
library;

import 'dart:math';
import '../core/constants.dart';
import '../core/models.dart';

/// Simple IoU-based multi-frame tracker.
///
/// For each new frame's detections, matches them to existing tracks
/// using IoU overlap. Maintains a trajectory buffer for speed calculation.
class ShuttleTracker {
  final List<_TrackedObject> _activeTracks = [];
  int _nextTrackId = 0;
  final int _maxMissedFrames;

  ShuttleTracker({int maxMissedFrames = 5})
      : _maxMissedFrames = maxMissedFrames;

  /// Update tracker with new frame detections.
  ///
  /// Returns the updated list of active trajectories.
  List<Trajectory> update(List<Detection> detections) {
    if (detections.isEmpty) {
      // Age all tracks
      _activeTracks.removeWhere((t) {
        t.missedFrames++;
        return t.missedFrames > _maxMissedFrames;
      });
      return _activeTracks.map((t) => t.trajectory).toList();
    }

    // Compute IoU matrix between active tracks and new detections
    final matched = <int>{};    // indices of matched detections
    final matchedTracks = <int>{}; // indices of matched tracks

    if (_activeTracks.isNotEmpty) {
      // Greedy matching: for each track, find best IoU detection
      for (int ti = 0; ti < _activeTracks.length; ti++) {
        double bestIou = 0.0;
        int bestDi = -1;

        final lastDet = _activeTracks[ti].lastDetection;

        for (int di = 0; di < detections.length; di++) {
          if (matched.contains(di)) continue;
          final iou = _computeIou(lastDet, detections[di]);
          if (iou > bestIou) {
            bestIou = iou;
            bestDi = di;
          }
        }

        if (bestIou > DetectionConfig.trackerIouThreshold && bestDi >= 0) {
          // Update track
          _activeTracks[ti].update(detections[bestDi]);
          matched.add(bestDi);
          matchedTracks.add(ti);
        }
      }
    }

    // Age unmatched tracks
    for (int ti = 0; ti < _activeTracks.length; ti++) {
      if (!matchedTracks.contains(ti)) {
        _activeTracks[ti].missedFrames++;
      }
    }
    _activeTracks.removeWhere((t) => t.missedFrames > _maxMissedFrames);

    // Create new tracks for unmatched detections
    for (int di = 0; di < detections.length; di++) {
      if (!matched.contains(di)) {
        _activeTracks.add(_TrackedObject(
          trackId: _nextTrackId++,
          detection: detections[di],
          bufferSize: DetectionConfig.trajectoryBufferSize,
        ));
      }
    }

    return _activeTracks.map((t) => t.trajectory).toList();
  }

  /// Get the primary (highest confidence / longest) active trajectory.
  Trajectory? get primaryTrajectory {
    if (_activeTracks.isEmpty) return null;
    // Pick the track with the most points
    _activeTracks.sort((a, b) =>
        b.trajectory.length.compareTo(a.trajectory.length));
    return _activeTracks.first.trajectory;
  }

  /// Reset all tracks.
  void reset() {
    _activeTracks.clear();
    _nextTrackId = 0;
  }

  /// IoU between the last known bbox of a track and a new detection.
  double _computeIou(Detection a, Detection b) {
    final aL = a.xCenter - a.width / 2, aT = a.yCenter - a.height / 2;
    final aR = a.xCenter + a.width / 2, aB = a.yCenter + a.height / 2;
    final bL = b.xCenter - b.width / 2, bT = b.yCenter - b.height / 2;
    final bR = b.xCenter + b.width / 2, bB = b.yCenter + b.height / 2;

    final interL = max(aL, bL);
    final interT = max(aT, bT);
    final interR = min(aR, bR);
    final interB = min(aB, bB);

    if (interL >= interR || interT >= interB) return 0.0;

    final interArea = (interR - interL) * (interB - interT);
    final aArea = a.width * a.height;
    final bArea = b.width * b.height;
    return interArea / (aArea + bArea - interArea);
  }
}

/// Internal tracked object state.
class _TrackedObject {
  final int trackId;
  final int bufferSize;
  final List<TrackPoint> _points = [];
  Detection lastDetection;
  int missedFrames = 0;

  _TrackedObject({
    required this.trackId,
    required Detection detection,
    this.bufferSize = 60,
  }) : lastDetection = detection {
    _addPoint(detection);
  }

  void update(Detection detection) {
    lastDetection = detection;
    missedFrames = 0;
    _addPoint(detection);
  }

  void _addPoint(Detection det) {
    _points.add(TrackPoint(
      frameIndex: det.frameIndex,
      timestamp: det.timestamp,
      pixel: det.centerPixel(
        DetectionConfig.modelInputSize,
        DetectionConfig.modelInputSize,
      ),
    ));
    // Ring buffer: keep only last N points
    if (_points.length > bufferSize) {
      _points.removeAt(0);
    }
  }

  Trajectory get trajectory => Trajectory(
        points: List.unmodifiable(_points),
        trackId: trackId,
      );
}
