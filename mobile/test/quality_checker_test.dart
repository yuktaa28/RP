import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:retinapulse/features/screening/analysis.dart';
import 'package:retinapulse/features/screening/quality_config.dart';

import 'quality_images.dart';

void main() {
  const checker = OnDeviceQualityChecker();

  test(
    'sharp centered image passes after downsampling and the API stays normalized',
    () async {
      final bytes = img.encodeJpg(field(size: 1024));
      final result = await checker.assess(bytes);
      expect(result.verdict, QualityVerdict.good);
      expect(result.reason, QualityReason.good);
      expect(result.score, inInclusiveRange(QualityConfig.passingScore, 100));
      const QualityChecker originalApi = checker;
      expect(await originalApi.check(bytes), result.score / 100);
    },
  );

  final cases = <String, (Uint8List Function(), QualityReason)>{
    'blurred': (
      () => img.encodePng(img.gaussianBlur(field(), radius: 10)),
      QualityReason.blurry,
    ),
    'too dark': (() => img.encodePng(field(light: 35)), QualityReason.tooDark),
    'overexposed': (
      () => img.encodePng(field(light: 250)),
      QualityReason.overexposed,
    ),
    'solid rectangle': (
      () => img.encodePng(
        img.fillRect(
          img.Image(width: 512, height: 512),
          x1: 55,
          y1: 55,
          x2: 457,
          y2: 457,
          color: img.ColorRgb8(130, 130, 130),
        ),
      ),
      QualityReason.noFundus,
    ),
    'clipped shadows despite normal mean': (
      () => img.encodePng(
        img.fillCircle(
          field(),
          x: 256,
          y: 256,
          radius: 130,
          color: img.ColorRgb8(0, 0, 0),
        ),
      ),
      QualityReason.tooDark,
    ),
    'truncated PNG': (
      () => Uint8List.sublistView(grayFrame(), 0, 40),
      QualityReason.invalidImage,
    ),
    'plain gray': (grayFrame, QualityReason.noFundus),
    'too small': (
      () => img.encodePng(field(radius: 0.16)),
      QualityReason.framing,
    ),
    'off center': (
      () => img.encodePng(field(center: 0.32, radius: 0.30)),
      QualityReason.framing,
    ),
    'not an image': (
      () => Uint8List.fromList([0, 1, 2]),
      QualityReason.invalidImage,
    ),
    'clipped highlights despite normal mean': (
      () {
        final image = field();
        img.fillCircle(
          image,
          x: 256,
          y: 256,
          radius: 100,
          color: img.ColorRgb8(255, 255, 255),
        );
        return img.encodePng(image);
      },
      QualityReason.overexposed,
    ),
  };
  for (final entry in cases.entries) {
    test('${entry.key} requires a retake', () async {
      final (sample, reason) = entry.value;
      final result = await checker.assess(sample());
      expect(result.verdict, QualityVerdict.retake);
      expect(result.reason, reason);
      expect(result.score, inInclusiveRange(0, QualityConfig.passingScore - 1));
    });
  }
}
