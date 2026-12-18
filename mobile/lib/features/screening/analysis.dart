import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models.dart';
import 'quality_analysis.dart';

export 'quality_analysis.dart'
    show QualityReason, QualityResult, QualityVerdict;

abstract interface class QualityChecker {
  /// Returns a score between 0 and 1.
  Future<double> check(Uint8List image);
}

typedef Classification = ({int grade, double confidence});

abstract interface class DrClassifier {
  Future<Classification> classify(Uint8List image);
}

class OnDeviceQualityChecker implements QualityChecker {
  const OnDeviceQualityChecker();

  Future<QualityResult> assess(Uint8List image) => assessImage(image);

  // Preserve the original normalized score for score-only callers.
  @override
  Future<double> check(Uint8List image) async =>
      (await assess(image)).normalized;
}

// The grade is still a fixed demo fixture, independent of image quality.
class MockDrClassifier implements DrClassifier {
  @override
  Future<Classification> classify(Uint8List image) async =>
      (grade: 2, confidence: 0.91);
}

final qualityProvider = Provider((ref) => const OnDeviceQualityChecker());
final classifierProvider = Provider<DrClassifier>((ref) => MockDrClassifier());

class Draft {
  const Draft(this.patient, this.image, this.quality);
  final Patient patient;
  final Uint8List image;
  final QualityResult quality;
}
