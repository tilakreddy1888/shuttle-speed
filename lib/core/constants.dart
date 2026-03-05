/// Physics and geometry constants for badminton court and Yonex Mavis 350 shuttle.
library;

class CourtDimensions {
  CourtDimensions._();

  /// Full court length in meters (long axis).
  static const double length = 13.40;

  /// Doubles court width in meters.
  static const double widthDoubles = 6.10;

  /// Singles court width in meters.
  static const double widthSingles = 5.18;

  /// Net height at center in meters.
  static const double netHeightCenter = 1.524;

  /// Net height at posts in meters.
  static const double netHeightPost = 1.55;

  /// Short service line distance from net in meters.
  static const double shortServiceLine = 1.98;

  /// Long service line distance from baseline (doubles) in meters.
  static const double longServiceLineDoubles = 0.76;
}

class ShuttlePhysics {
  ShuttlePhysics._();

  /// Yonex Mavis 350 mass in kg.
  static const double mass = 0.005;

  /// Skirt diameter in meters.
  static const double skirtDiameter = 0.068;

  /// Cross-section area in m² (π * r²).
  static const double crossSectionArea = 0.00363;

  /// Drag coefficient for plastic shuttle.
  static const double dragCoefficient = 0.60;

  /// Air density at sea level in kg/m³.
  static const double airDensity = 1.225;

  /// Pre-computed drag constant k = (Cd * ρ * A) / (2 * m).
  static double get dragConstant =>
      (dragCoefficient * airDensity * crossSectionArea) / (2 * mass);

  /// Terminal velocity in m/s.
  static const double terminalVelocity = 6.7;
}

class DetectionConfig {
  DetectionConfig._();

  /// Minimum confidence threshold for YOLO detections.
  static const double minConfidence = 0.45;

  /// NMS IoU threshold.
  static const double nmsIouThreshold = 0.5;

  /// Model input size (square).
  static const int modelInputSize = 640;

  /// Minimum acceleration (m/s²) to classify as a smash impact.
  static const double smashAccelerationThreshold = 800.0;

  /// Number of post-impact frames to analyze for speed.
  static const int postImpactFrameWindow = 20;

  /// Trajectory buffer size (frames).
  static const int trajectoryBufferSize = 60;

  /// IoU threshold for simple tracker association.
  static const double trackerIouThreshold = 0.3;
}

class AppConstants {
  AppConstants._();

  /// Preferred camera FPS for live mode.
  static const int preferredFps = 240;

  /// Fallback FPS if 240 not available.
  static const int fallbackFps = 120;

  /// Maximum video duration for analysis in seconds.
  static const int maxVideoDurationSec = 60;

  /// Speed conversion: m/s to km/h.
  static const double msToKmh = 3.6;

  /// App name.
  static const String appName = 'ShuttleSpeed';

  /// App version.
  static const String appVersion = '1.0.0';
}
