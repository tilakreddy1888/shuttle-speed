/// Court calibration: homography computation from court corners.
library;

import 'dart:math';
import '../core/models.dart';
import '../core/constants.dart';

/// Computes and applies a homography matrix to convert
/// pixel coordinates to real-world court coordinates in meters.
class CourtCalibrator {
  /// The 3×3 homography matrix (row-major, 9 elements).
  // ignore: non_constant_identifier_names
  List<double>? _H;

  /// Whether calibration has been performed.
  bool get isCalibrated => _H != null;

  /// Standard court corner positions in real-world meters.
  /// Origin at top-left of the doubles court.
  static const Map<String, Point<double>> courtPointsMeters = {
    'top_left': Point(0.0, 0.0),
    'top_right': Point(CourtDimensions.widthDoubles, 0.0),
    'bottom_right': Point(CourtDimensions.widthDoubles, CourtDimensions.length),
    'bottom_left': Point(0.0, CourtDimensions.length),
  };

  /// Ordered list of world points matching the order of pixel corners.
  static final List<Point<double>> worldCornersOrdered = [
    courtPointsMeters['top_left']!,
    courtPointsMeters['top_right']!,
    courtPointsMeters['bottom_right']!,
    courtPointsMeters['bottom_left']!,
  ];

  /// Calibrate using 4 pixel corner points marked by the user.
  ///
  /// [pixelCorners] must be in order: top-left, top-right, bottom-right, bottom-left.
  /// Returns a [CalibrationProfile] with the computed homography.
  CalibrationProfile calibrate({
    required List<Point<double>> pixelCorners,
    required String profileName,
  }) {
    if (pixelCorners.length != 4) {
      throw ArgumentError('Exactly 4 corner points required.');
    }

    _H = _computeHomography(pixelCorners, worldCornersOrdered);

    return CalibrationProfile(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: profileName,
      pixelCorners: pixelCorners,
      worldCorners: worldCornersOrdered,
      homographyMatrix: List.from(_H!),
      createdAt: DateTime.now(),
      validationError: _estimateError(pixelCorners),
    );
  }

  /// Load a previously saved calibration profile.
  void loadProfile(CalibrationProfile profile) {
    _H = List.from(profile.homographyMatrix);
  }

  /// Transform a pixel point to real-world meters using the homography.
  Point<double> pixelToWorld(double px, double py) {
    if (_H == null) {
      throw StateError('Not calibrated. Call calibrate() first.');
    }
    final h = _H!;
    // H * [px, py, 1]^T
    final w = h[6] * px + h[7] * py + h[8];
    final x = (h[0] * px + h[1] * py + h[2]) / w;
    final y = (h[3] * px + h[4] * py + h[5]) / w;
    return Point(x, y);
  }

  /// Transform a real-world point back to pixel coordinates (inverse).
  Point<double> worldToPixel(double wx, double wy) {
    if (_H == null) {
      throw StateError('Not calibrated. Call calibrate() first.');
    }
    // Compute inverse homography
    final hInv = _invertHomography(_H!);
    final w = hInv[6] * wx + hInv[7] * wy + hInv[8];
    final x = (hInv[0] * wx + hInv[1] * wy + hInv[2]) / w;
    final y = (hInv[3] * wx + hInv[4] * wy + hInv[5]) / w;
    return Point(x, y);
  }

  /// Compute a 3×3 homography using Direct Linear Transform (DLT).
  ///
  /// Solves for H such that dst = H * src for 4+ point correspondences.
  List<double> _computeHomography(
    List<Point<double>> src,
    List<Point<double>> dst,
  ) {
    // Build the 8×9 matrix A for the DLT
    // For each correspondence: two equations
    final n = src.length;
    final A = List.generate(2 * n, (_) => List.filled(9, 0.0));

    for (int i = 0; i < n; i++) {
      final sx = src[i].x, sy = src[i].y;
      final dx = dst[i].x, dy = dst[i].y;

      // Row 2i:   [-sx, -sy, -1, 0, 0, 0, sx*dx, sy*dx, dx]
      A[2 * i][0] = -sx;
      A[2 * i][1] = -sy;
      A[2 * i][2] = -1;
      A[2 * i][6] = sx * dx;
      A[2 * i][7] = sy * dx;
      A[2 * i][8] = dx;

      // Row 2i+1:  [0, 0, 0, -sx, -sy, -1, sx*dy, sy*dy, dy]
      A[2 * i + 1][3] = -sx;
      A[2 * i + 1][4] = -sy;
      A[2 * i + 1][5] = -1;
      A[2 * i + 1][6] = sx * dy;
      A[2 * i + 1][7] = sy * dy;
      A[2 * i + 1][8] = dy;
    }

    // Solve Ah = 0 using SVD-like approach.
    // For exactly 4 points (8 equations, 9 unknowns), we solve the
    // homogeneous system. Here we use a simplified Gaussian elimination
    // approach since SVD is complex without a linear algebra library.
    //
    // In production, use OpenCV's findHomography or a proper SVD.
    final h = _solveHomogeneous(A);

    // Normalize so h[8] = 1
    final scale = h[8] != 0 ? h[8] : 1.0;
    return h.map((v) => v / scale).toList();
  }

  /// Solve homogeneous system Ah = 0 for the nullspace.
  /// Simplified approach: fix h[8] = 1 and solve the 8×8 system.
  List<double> _solveHomogeneous(List<List<double>> A) {
    final n = A.length; // 8
    // Move last column to RHS: A'h' = -a9
    // ignore: non_constant_identifier_names
    final A8 = List.generate(n, (i) => List.generate(8, (j) => A[i][j]));
    final b = List.generate(n, (i) => -A[i][8]);

    // Gaussian elimination with partial pivoting
    for (int col = 0; col < 8; col++) {
      // Find pivot
      int pivotRow = col;
      double pivotVal = A8[col][col].abs();
      for (int row = col + 1; row < n; row++) {
        if (A8[row][col].abs() > pivotVal) {
          pivotVal = A8[row][col].abs();
          pivotRow = row;
        }
      }

      // Swap rows
      if (pivotRow != col) {
        final tmpRow = A8[col];
        A8[col] = A8[pivotRow];
        A8[pivotRow] = tmpRow;
        final tmpB = b[col];
        b[col] = b[pivotRow];
        b[pivotRow] = tmpB;
      }

      // Eliminate
      final pivot = A8[col][col];
      if (pivot.abs() < 1e-10) continue;

      for (int row = col + 1; row < n; row++) {
        final factor = A8[row][col] / pivot;
        for (int j = col; j < 8; j++) {
          A8[row][j] -= factor * A8[col][j];
        }
        b[row] -= factor * b[col];
      }
    }

    // Back-substitution
    final x = List.filled(8, 0.0);
    for (int i = 7; i >= 0; i--) {
      double sum = b[i];
      for (int j = i + 1; j < 8; j++) {
        sum -= A8[i][j] * x[j];
      }
      x[i] = A8[i][i].abs() > 1e-10 ? sum / A8[i][i] : 0.0;
    }

    return [...x, 1.0]; // h[0..7] + h[8]=1
  }

  /// Invert a 3×3 homography matrix.
  List<double> _invertHomography(List<double> h) {
    final a = h[0], b = h[1], c = h[2];
    final d = h[3], e = h[4], f = h[5];
    final g = h[6], hi = h[7], k = h[8];

    final det = a * (e * k - f * hi) - b * (d * k - f * g) + c * (d * hi - e * g);
    if (det.abs() < 1e-10) return List.filled(9, 0.0);

    final invDet = 1.0 / det;
    return [
      (e * k - f * hi) * invDet,
      (c * hi - b * k) * invDet,
      (b * f - c * e) * invDet,
      (f * g - d * k) * invDet,
      (a * k - c * g) * invDet,
      (c * d - a * f) * invDet,
      (d * hi - e * g) * invDet,
      (b * g - a * hi) * invDet,
      (a * e - b * d) * invDet,
    ];
  }

  /// Estimate the reprojection error of the calibration.
  double _estimateError(List<Point<double>> pixelCorners) {
    if (_H == null) return double.infinity;
    double totalError = 0;
    for (int i = 0; i < pixelCorners.length; i++) {
      final computed = pixelToWorld(pixelCorners[i].x, pixelCorners[i].y);
      final expected = worldCornersOrdered[i];
      final err = sqrt(
        pow(computed.x - expected.x, 2) + pow(computed.y - expected.y, 2),
      );
      totalError += err;
    }
    return totalError / pixelCorners.length;
  }
}
