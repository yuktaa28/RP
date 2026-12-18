import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models.dart';

abstract interface class QualityChecker {
  /// Returns a score between 0 and 1.
  Future<double> check(Uint8List image);
}

typedef Classification = ({int grade, double confidence});

abstract interface class DrClassifier {
  Future<Classification> classify(Uint8List image);
}

// Deliberately independent of the image. These are UI fixtures, not predictions.
class MockQualityChecker implements QualityChecker {
  @override
  Future<double> check(Uint8List image) async => 0.86;
}

class MockDrClassifier implements DrClassifier {
  @override
  Future<Classification> classify(Uint8List image) async =>
      (grade: 2, confidence: 0.91);
}

final qualityProvider = Provider<QualityChecker>((ref) => MockQualityChecker());
final classifierProvider = Provider<DrClassifier>((ref) => MockDrClassifier());

class Draft {
  const Draft(this.patient, this.image, this.quality);
  final Patient patient;
  final Uint8List image;
  final double quality;
}
