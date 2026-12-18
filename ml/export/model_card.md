# RetinaPulse DR classifier

Not clinically validated. Demonstration only.

Screening aid only. Not a diagnosis. Consult an ophthalmologist.

## Intended use

Hackathon prototype for offline screening demonstrations on public samples.
The classifier returns five softmax scores in grade order from 0 through 4
(No DR, Mild, Moderate, Severe, Proliferative). The planned baseline uses
ImageNet-pretrained MobileNetV3-Small. EfficientNet-B0 is the comparison.

## Data and split

Use the labeled training images of APTOS 2019 Blindness Detection.
Stratify by image grade with seed 42 into 70% training, 15% validation and
15% test. Use training counts for class weights and validation loss to choose
the checkpoint. Reserve IDRiD and Messidor-2 for separate evaluation.

## Metrics

**Pending a trained APTOS run.** There are no measured clinical performance
estimates in this repository. Running `training.evaluate` fills the output
model card with the split counts, accuracy, quadratic weighted kappa, per-grade
precision and recall, and sensitivity and specificity for grade ≥ 2.
The confusion matrix and sample counts go to `reports/metrics.json`.
After export, see `reports/tflite_verification.json` for the maximum absolute
probability difference and top-1 agreement across 50 test images.

## Limitations

Image-level splits can contain related images from the same patient. Rare
grades, image quality, camera type and population differences can change
performance. Softmax confidence is uncalibrated. A CAM shows coarse class
evidence and cannot identify or rule out lesions. An ophthalmologist must
assess suspected disease.
