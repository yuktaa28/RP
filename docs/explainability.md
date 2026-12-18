# Class activation maps for RetinaPulse

Screening aid only. Not a diagnosis. Consult an ophthalmologist.

The last spatial activations feed global average pooling and then a single
five-class dense layer. This lets the app compute a class activation map
(CAM) offline, without gradients. Package the following files together from
one export and keep their versions aligned.

| File | Contract |
| --- | --- |
| `retinapulse.tflite` | Five float32 softmax probabilities in `labels.txt` order |
| `retinapulse_cam.tflite` | Float32 activations `[1, H, W, C]` just before pooling |
| `cam_weights.npy` | Float32 NumPy array of dense weights `[C, 5]` in row-major order |

At 224 × 224, the map is 7 × 7 with 576 channels for MobileNetV3-Small
or 1280 for EfficientNet-B0. Check tensor dimensions at runtime.

1. [Preprocess the RGB image](../ml/export/preprocessing.md) once. Retain
   the crop bounds and run the classifier. Let `g` be its top-1 grade.
2. If the user requests a heatmap, pass that same input to the CAM model.
   Read the NumPy header before interpreting the matrix bytes. Confirm that
   the channel count and class count agree with the models.
3. Compute a weighted sum at every location. For each `y, x` use
   `M[y,x] = sum(features[0,y,x,c] * weights[c,g] for c in 0..C-1)`.
   In Keras, `mean(M) + bias[g]` equals the class logit before softmax.
   Bias is constant over the image and drops out of the overlay. Dynamic
   quantization may introduce small differences between the two graphs.
4. Show positive evidence with `P = max(0, M)`. If the range is negligible
   or any value is nonfinite, omit the overlay. Otherwise normalize with
   `(P - min(P)) / (max(P) - min(P))`.
5. Bilinearly resize the map to the original crop rectangle and overlay it
   there at low opacity. Keep the rest of the frame clear and allow the
   original image to be viewed.

A 7 × 7 grid has limited resolution. Camera artifacts and borders can activate
it. Color intensity describes relative evidence for one class in one image.
It cannot establish lesion boundaries, disease severity or clinical certainty.
Display the disclaimer above on every result screen and PDF.
