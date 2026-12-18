# RetinaPulse training on Kaggle

Train a five-grade DR classifier on the public APTOS 2019 training set and
export two models for offline inference. Grade order is 0 No DR, 1 Mild,
2 Moderate, 3 Severe and 4 Proliferative.

**Screening aid only. Not a diagnosis. Consult an ophthalmologist.**

## Run the notebook

1. Sign in to Kaggle and open [APTOS 2019 Blindness Detection](https://www.kaggle.com/competitions/aptos2019-blindness-detection/data).
   Read and accept the competition rules for access. Keep the data on Kaggle.
2. Create a **New Notebook**. Choose **File → Import Notebook** and upload
   [train_dr.ipynb](notebooks/train_dr.ipynb). In **Settings**, select a free
   GPU such as a T4. Use the stock Python image with TensorFlow 2.21 and
   Keras 3. The scripts use its installed GPU stack.
3. Click **Add data**, select **Competitions**, search for **APTOS 2019
   Blindness Detection** and click **+**. Expand the input and check for
   `train.csv` and `train_images/`. The notebook checks both common Kaggle
   mount paths. Set `DATA` to the displayed parent directory if needed.
   **No Kaggle API key is needed.**
4. Choose one way to supply the version-controlled Python package.
   - **Upload** works with a local branch or private repo. From the repo
     root run `git archive --format=zip -o /tmp/retinapulse-scripts.zip HEAD ml/training`
     after committing. Create a private Kaggle dataset from the ZIP and
     attach it via **Add data**. In the first code cell set `UPLOADED_ML`
     to the extracted directory containing `training/`, for example
     `Path("/kaggle/input/retinapulse-scripts/ml")`. Check the mounted path.
   - **Clone** works once a public branch or tag containing these files is
     available. Enable **Internet**, leave `UPLOADED_ML = None`, and set
     `REF` to that branch or tag. The default is `feature/ml-training`.
     Use `main` after merge. Start a fresh session when changing refs.
5. For ImageNet weights, enable **Internet** for Keras to download the
   selected backbone, or use the attached-file option below. Leave
   `MODEL = "mobilenetv3small"` for the first run. Click **Run All** to
   train, evaluate, export and verify. Use **Save Version** to persist the
   notebook outputs. Download `reports/`, `export/` and `checkpoints/` from
   `/kaggle/working/mobilenetv3small/ml/` before discarding the session.
6. For the comparison, run with `MODEL = "efficientnetb0"` and the same
   data. Each architecture has a separate output folder. Use one model
   per free session if needed. Make model and threshold choices using
   validation results before inspecting the final held-out scores.

### If internet is disabled

Use **Upload** above. Download the corresponding official Keras weights
beforehand, keep the filename, attach the file as a private Kaggle input
and set `WEIGHT_DIR` to its containing `Path`. The notebook copies the file
into the writable Keras cache. Keras checks the file hash.

- [weights_mobilenet_v3_small_224_1.0_float_no_top_v2.h5](https://storage.googleapis.com/tensorflow/keras-applications/mobilenet_v3/weights_mobilenet_v3_small_224_1.0_float_no_top_v2.h5)
- [efficientnetb0_notop.h5](https://storage.googleapis.com/keras-applications/efficientnetb0_notop.h5)

### Resume

Rerun the training cell after an interruption. For a new session, attach
the saved output as an input, set `PREVIOUS` to the mounted `checkpoints/`
directory containing `state.json` and all epoch files, then run the notebook.
Use the same scripts, dataset, model, batch size, epoch limits and precision.
An existing completed run skips training. A new experiment needs a fresh
output folder.

## Local commands

From `ml/` on Python 3.11, the pinned dependencies reproduce the training
and test environment. The public APTOS training images must be available
outside Git as `train_images/<id_code>.png` alongside `train.csv` with
`id_code,diagnosis` columns. The unlabeled competition test set is unused.

```bash
python3.11 -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements.txt
python -m pytest -q
export APTOS_DIR=/path/to/aptos2019-blindness-detection
export PYTHONHASHSEED=42 KERAS_BACKEND=tensorflow
python -m training.train --model mobilenetv3small --resume
python -m training.evaluate
python -m training.export_tflite
```

All three commands accept `--data-dir PATH` and `--output-dir PATH`.
Outputs default to this `ml/` folder. For separate local runs pass the same
`--output-dir artifacts/<model>` to each command. Evaluation populates
the model card in that output directory. Keep private data, checkpoints,
reports and exported weights out of commits.

## Experiment details

- Sort image IDs, stratify twice with seed 42, and split 70/15/15. For
  3,662 images that gives 2,563 train, 549 validation and 550 test.
  A digest of image IDs, grades and membership guards against using
  different splits for training, resume, evaluation and export.
- [Preprocess RGB](export/preprocessing.md) once per image and cache
  training and validation tensors in RAM (about 1.75 GiB for APTOS).
  Shuffle and augment training batches only, using horizontal flips,
  rotations up to 12°, uniform zoom up to 5% and brightness shifts up to
  6% of the input range. Class weights are `N / (5 × class_count)` on train.
- Both backbones use ImageNet weights and a global-average-pooling head.
  Fit the head for up to four epochs at 0.001, then fine-tune the last
  30 layers, keeping batch normalization frozen, for up to eight epochs
  at 0.00001. Use batch size 32, GPU mixed precision and float32 outputs.
  CPU runs use float32. Epoch seeds derive from 42. Deterministic TensorFlow
  operations are enabled. Hardware and library changes can affect rounding.
- Save a full Keras checkpoint with optimizer state every epoch. Stop
  each phase after three epochs without validation loss improvement.
  Start fine-tuning from the best frozen checkpoint. Evaluate the lowest
  validation loss across both phases.

## Outputs

| Under the output directory | Contents |
| --- | --- |
| `checkpoints/` | Epoch models and `state.json` with settings, history and selected checkpoint |
| `reports/metrics.json` | Accuracy, quadratic weighted kappa, per-grade precision, recall, support, confusion matrix and referable-DR counts, sensitivity and specificity |
| `reports/confusion_matrix.png`, `reports/precision_recall.png` | True grades by predicted grades and per-class scores |
| `export/model_card.md` | Dataset, split, limitations and measured Keras metrics after evaluation |
| `export/retinapulse.tflite`, `export/labels.txt` | Dynamic-range quantized classifier and label order |
| `export/retinapulse_cam.tflite`, `export/cam_weights.npy` | Spatial features and dense kernel for [on-device CAM](../docs/explainability.md) |
| `reports/tflite_verification.json` | Maximum absolute difference over all probabilities and fraction of matching top-1 grades on 50 distinct test images sampled with seed 42 |

Referral metrics compare true and predicted grades ≥ 2 against grades 0–1.
A class with an undefined precision or recall scores zero. An undefined binary
rate or kappa is stored as JSON `null`. Review quantization differences and
disagreements before manually packaging a model. Agreement measures conversion
fidelity and says nothing about clinical accuracy.

## External evaluation only

For a permitted IDRiD or Messidor-2 evaluation, prepare a CSV headed
`path,grade` with relative paths and harmonized grades 0–4. Confirm the
source grading scheme before mapping labels. Supply this manifest exclusively
to `training.evaluate` with a completed APTOS output directory.

```bash
python -m training.evaluate --external idrid --manifest /path/to/idrid/eval.csv
python -m training.evaluate --external messidor2 --manifest /path/to/messidor2/eval.csv
```

Each command writes a separate folder under `reports/`. Training has no
external-manifest option. Use only public sample images and synthetic
fixtures. Clear notebook outputs before committing edits.
