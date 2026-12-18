import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'quality_config.dart';

enum QualityReason {
  good,
  blurry,
  tooDark,
  overexposed,
  noFundus,
  framing,
  invalidImage,
}

enum QualityVerdict { good, retake }

class QualityResult {
  const QualityResult(this.score, this.reason);
  final int score;
  final QualityReason reason;
  QualityVerdict get verdict => reason == QualityReason.good
      ? QualityVerdict.good
      : QualityVerdict.retake;
  double get normalized => score / 100;
}

// The isolate receives only encoded bytes. No image files or shared result state.
Future<QualityResult> assessImage(Uint8List bytes) => Isolate.run(() {
  img.Decoder.defaultMaxPixels = QualityConfig.maxPixels;
  final img.Image? decoded;
  try {
    decoded = img.decodeImage(bytes, frame: 0);
  } on img.ImageException {
    return const QualityResult(0, QualityReason.invalidImage);
  }
  if (decoded == null) {
    return const QualityResult(0, QualityReason.invalidImage);
  }
  return _assess(_resize(decoded));
});

img.Image _resize(img.Image source) {
  final orientation = source.exif.imageIfd.orientation ?? 1;
  final rotated = orientation >= 5 && orientation <= 8;
  final width = rotated ? source.height : source.width;
  final height = rotated ? source.width : source.height;
  final scale = min(1.0, QualityConfig.longSide / max(width, height));
  if (source.hasPalette) source = source.convert(numChannels: 4);
  final resized = img.copyResize(
    source,
    width: max(1, (width * scale).round()),
    height: max(1, (height * scale).round()),
    interpolation: img.Interpolation.average,
  );
  return resized.format == img.Format.uint8 && resized.numChannels >= 3
      ? resized
      : resized.convert(format: img.Format.uint8, numChannels: 4);
}

QualityResult _assess(img.Image image) {
  // A one-pixel background rim simplifies both the perimeter and Laplacian.
  final stride = image.width + 2;
  final gray = Uint8List(stride * (image.height + 2));
  final histogram = Int32List(256);
  for (final p in image) {
    final luma = (299 * p.r + 587 * p.g + 114 * p.b + 500) ~/ 1000;
    final value = (luma * p.a) ~/ 255;
    gray[(p.y + 1) * stride + p.x + 1] = value;
    histogram[value]++;
  }
  final total = image.width * image.height;
  var background = 0;
  var count = histogram[0];
  while (count < total * QualityConfig.backgroundQuantile) {
    count += histogram[++background];
  }
  final mask = _largestBlob(
    gray,
    stride,
    background + QualityConfig.minContrast,
  );
  final field = _measure(mask, gray, stride);
  final areaRatio = field.area / total;
  final candidate = areaRatio >= QualityConfig.minCandidateArea;
  // Use the full frame for exposure feedback when thresholding found no field.
  final light = _exposure(
    candidate ? field.histogram : histogram,
    candidate ? field.area : total,
  );
  final shape =
      candidate &&
      field.circularity >= QualityConfig.minCircularity &&
      field.boxFill <= QualityConfig.maxBoxFill;
  // A zero offset or empty histogram tail imposes no limit (+infinity).
  final framing = min(
    areaRatio / QualityConfig.minAreaRatio,
    QualityConfig.maxCenterOffset / field.offset,
  );
  final focus = field.variance / QualityConfig.minLaplacianVariance;

  final QualityReason reason;
  if (light.dark < 1) {
    reason = QualityReason.tooDark;
  } else if (light.bright < 1) {
    reason = QualityReason.overexposed;
  } else if (!shape) {
    reason = QualityReason.noFundus;
  } else if (framing < 1) {
    reason = QualityReason.framing;
  } else if (focus < 1) {
    reason = QualityReason.blurry;
  } else {
    reason = QualityReason.good;
  }
  // Each ratio is 1 at its acceptance limit. A strong measurement cannot
  // compensate for a failing one. No visible field scores zero.
  final weakest = min(min(light.dark, light.bright), min(framing, focus));
  final score = shape
      ? min(100, (QualityConfig.passingScore * weakest).floor())
      : 0;
  return QualityResult(score, reason);
}

({double dark, double bright}) _exposure(Int32List histogram, int count) {
  int sum = 0, black = 0, white = 0;
  for (var i = 0; i < 256; i++) {
    sum += i * histogram[i];
    if (i <= QualityConfig.blackBin) black += histogram[i];
    if (i >= QualityConfig.whiteBin) white += histogram[i];
  }
  final mean = sum / count;
  return (
    dark: min(
      mean / QualityConfig.minBrightness,
      QualityConfig.maxBlackFraction * count / black,
    ),
    bright: min(
      (255 - mean) / (255 - QualityConfig.maxBrightness),
      QualityConfig.maxWhiteFraction * count / white,
    ),
  );
}

// Iterative four-connected flood fill, reusing one queue even for noisy frames.
Uint8List _largestBlob(Uint8List gray, int stride, int threshold) {
  final labels = Int32List(gray.length);
  final queue = Int32List(gray.length);
  final offsets = [-1, 1, -stride, stride];
  int fill(int start, int target, int replacement) {
    labels[start] = replacement;
    queue[0] = start;
    var end = 1;
    for (var head = 0; head < end; head++) {
      for (final step in offsets) {
        final next = queue[head] + step;
        if (next >= 0 && next < labels.length && labels[next] == target) {
          labels[next] = replacement;
          queue[end++] = next;
        }
      }
    }
    return end;
  }

  for (var i = 0; i < gray.length; i++) {
    if (gray[i] > threshold) labels[i] = 1;
  }
  int largest = 0, winner = -1, label = 1;
  for (var i = 0; i < labels.length; i++) {
    if (labels[i] != 1) continue;
    final area = fill(i, 1, ++label);
    if (area > largest) {
      largest = area;
      winner = label;
    }
  }

  // Retain enclosed dark features (vessels) when measuring the field.
  for (var i = 0; i < labels.length; i++) {
    labels[i] = labels[i] == winner ? 1 : 0;
  }
  fill(0, 0, 2);
  final mask = Uint8List(gray.length);
  for (var i = 0; i < mask.length; i++) {
    if (labels[i] != 2) mask[i] = 1;
  }
  return mask;
}

typedef _Field = ({
  int area,
  double circularity,
  double boxFill,
  double offset,
  double variance,
  Int32List histogram,
});

_Field _measure(Uint8List mask, Uint8List gray, int stride) {
  final width = stride - 2, height = mask.length ~/ stride - 2;
  final histogram = Int32List(256);
  int left = width, top = height, right = 0, bottom = 0;
  int area = 0, xSum = 0, ySum = 0, axial = 0, diagonal = 0;
  int n = 0, sum = 0, squares = 0;
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final i = (y + 1) * stride + x + 1;
      if (mask[i] == 0) continue;
      histogram[gray[i]]++;
      area++;
      xSum += x;
      ySum += y;
      left = min(left, x);
      right = max(right, x);
      top = min(top, y);
      bottom = max(bottom, y);
      final outside =
          4 - mask[i - 1] - mask[i + 1] - mask[i - stride] - mask[i + stride];
      axial += outside;
      diagonal +=
          4 -
          mask[i - stride - 1] -
          mask[i - stride + 1] -
          mask[i + stride - 1] -
          mask[i + stride + 1];
      // Exclude the high-contrast rim, which could mask a blurred interior.
      if (outside != 0) continue;
      final lap =
          gray[i - 1] +
          gray[i + 1] +
          gray[i - stride] +
          gray[i + stride] -
          4 * gray[i];
      n++;
      sum += lap;
      squares += lap * lap;
    }
  }
  // Crofton perimeter in four directions reduces pixel stair-step bias.
  final perimeter = pi / 8 * (axial + diagonal / sqrt2);
  final dx = area == 0 ? 0.0 : (xSum / area + 0.5) / width - 0.5;
  final dy = area == 0 ? 0.0 : (ySum / area + 0.5) / height - 0.5;
  return (
    area: area,
    histogram: histogram,
    circularity: area == 0
        ? 0.0
        : min(1.0, 4 * pi * area / (perimeter * perimeter)),
    boxFill: area == 0 ? 0.0 : area / ((right - left + 1) * (bottom - top + 1)),
    offset: sqrt(dx * dx + dy * dy),
    variance: n == 0 ? 0.0 : (n * squares - sum * sum) / (n * n),
  );
}
