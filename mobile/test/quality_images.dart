import 'dart:typed_data';

import 'package:image/image.dart' as img;

// A bright field with narrow branching lines and a dark surround.
img.Image field({
  int size = 512,
  double center = 0.5,
  double radius = 0.4,
  int light = 145,
}) {
  final image = img.Image(width: size, height: size);
  final x = (size * center).round();
  final y = size ~/ 2;
  final r = (size * radius).round();
  img.fillCircle(
    image,
    x: x,
    y: y,
    radius: r,
    color: img.ColorRgb8(light, light, light),
  );
  final dark = light ~/ 2;
  final line = img.ColorRgb8(dark, dark, dark);
  for (final sign in [-1, 1]) {
    for (final slope in [-2, -1, 0, 1, 2]) {
      img.drawLine(
        image,
        x1: x,
        y1: y,
        x2: x + sign * (r * 0.65).round(),
        y2: y + slope * (r ~/ 3),
        color: line,
        thickness: 3,
      );
    }
  }
  return image;
}

Uint8List grayFrame() => img.encodePng(
  img.fill(
    img.Image(width: 320, height: 240),
    color: img.ColorRgb8(128, 128, 128),
  ),
);
