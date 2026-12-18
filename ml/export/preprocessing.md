# RetinaPulse mobile image inputs

Both TFLite models accept one HWC image in a float32 tensor of shape
`[1, 224, 224, 3]`. The source of truth is
[`training/preprocess.py`](../training/preprocess.py). Apply these steps once
to the full image that passed quality review. Use the same tensor for
classification and CAM.

1. Decode to upright, 8-bit RGB, discarding alpha. OpenCV reads BGR via
   `IMREAD_COLOR`, so Python reverses the channels. Flutter should start
   directly from RGB.
2. Compute 8-bit grayscale with OpenCV `COLOR_RGB2GRAY` (rounded
   `0.299 R + 0.587 G + 0.114 B`). For matching byte arithmetic use
   `(9798*R + 19235*G + 3735*B + 16384) >> 15`. Use pixels **strictly above 7** to
   find the smallest axis-aligned rectangle containing them all. Keep
   everything inside, including dark pixels. Both endpoints are inclusive.
   Keep the full frame if the mask is empty. Remember the rectangle for CAM.
3. Stretch the cropped RGB bytes to 224 × 224, without padding, using
   OpenCV `INTER_LINEAR_EXACT` (bilinear, pixel centers, edge clamping).
   For column `x`, sample at `(x + 0.5) * cropWidth / 224 - 0.5` within
   the crop. Use the same rule vertically. Clamp coordinates to the crop.
   For each axis let `w = round(256 * fractionalPart)` and give the two
   neighboring pixels weights `256 - w` and `w`. Multiply the x and y weights
   per neighbor. For each channel compute `(weightedSum + 32768) >> 16`
   across the four neighbors before converting to float32.
4. For each float32 channel, convolve horizontally and vertically with a
   Gaussian of sigma 10 pixels. Use offsets −30 through 30 and normalize
   `exp(-i² / 200)` to sum to one across the 61 taps. Mirror at the edge
   without repeating the endpoint (`BORDER_REFLECT_101`, so −1 maps to 1).
5. Apply Ben Graham contrast enhancement per channel with
   `clamp(4 * (pixel - blurred) + 128, 0, 255)`. Keep fractional values.
6. Pack row-major float32 RGB in **[0, 255]**. Scaling runs inside the
   graphs. MobileNetV3-Small uses `x / 127.5 - 1`. EfficientNet-B0 uses
   `x / 255` followed by its pretrained channel normalization. Skip all
   additional scaling and augmentation on the device.

For a quick check, a uniform input should give about 128 in every output
channel. A black frame still needs a retake. The fallback only keeps this
function defined for empty masks. Check a nonuniform synthetic pattern
against Python when porting interpolation and Gaussian rounding.
