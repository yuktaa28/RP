"""Shared experiment defaults and command-line paths."""

import argparse
import json
import os
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
APTOS = Path("/kaggle/input/aptos2019-blindness-detection")
SEED = 42
SIZE = 224
LABELS = ("No DR", "Mild", "Moderate", "Severe", "Proliferative")
MODELS = ("mobilenetv3small", "efficientnetb0")
BATCH = 32
FROZEN_EPOCHS = 4
FINE_EPOCHS = 8
TOP_LAYERS = 30
PATIENCE = 3
LEARNING_RATES = {"frozen": 1e-3, "fine": 1e-5}
VERIFY_COUNT = 50
DISCLAIMER = "Screening aid only. Not a diagnosis. Consult an ophthalmologist."


def parser(description):
    cli = argparse.ArgumentParser(description=description)
    cli.add_argument("--data-dir", type=Path, default=Path(os.getenv("APTOS_DIR", APTOS)),
                     help="APTOS directory containing train.csv and train_images/")
    cli.add_argument("--output-dir", type=Path, default=ROOT,
                     help="Writable ml directory for this experiment")
    return cli


def seed_runtime():
    import tensorflow as tf

    tf.keras.utils.set_random_seed(SEED)  # Python, NumPy and TensorFlow
    tf.config.experimental.enable_op_determinism()


def write_json(path, values):
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(".tmp")
    tmp.write_text(json.dumps(values, indent=2, allow_nan=False) + "\n")
    tmp.replace(path)
