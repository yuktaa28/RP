// Prototype defaults, mirrored in ml/quality/quality_reference.py.
// Calibrate against public examples from the target camera before use.
abstract final class QualityConfig {
  static const maxPixels = 16000000;
  static const longSide = 512;

  // Threshold relative to the darker background. Ignore tiny bright specks.
  static const backgroundQuantile = 0.05;
  static const minContrast = 18;
  static const minCandidateArea = 0.01;
  static const minCircularity = 0.72;
  static const maxBoxFill = 0.92;
  static const minAreaRatio = 0.26;
  static const maxCenterOffset = 0.15;

  // 8-bit luminance and clipped tails of the fundus histogram.
  static const minBrightness = 48;
  static const maxBrightness = 210;
  static const blackBin = 18;
  static const whiteBin = 245;
  static const maxBlackFraction = 0.35;
  static const maxWhiteFraction = 0.20;

  static const minLaplacianVariance = 40;
  static const passingScore = 60;
}
