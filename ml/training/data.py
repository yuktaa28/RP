"""APTOS-only splits and a separate evaluation-only manifest reader."""

import csv
import hashlib
import json
from pathlib import Path

import numpy as np
from sklearn.model_selection import train_test_split

from .config import LABELS, SEED, SIZE
from .preprocess import load_image


def _read(manifest, root, image_key, grade_key, suffix=""):
    rows = {}
    with manifest.open(encoding="utf-8-sig", newline="") as stream:
        for row in csv.DictReader(stream):
            name = row[image_key].strip()
            path = Path(name + suffix)
            grade = int(row[grade_key])
            if not name or path.is_absolute() or ".." in path.parts or path in rows:
                raise ValueError(f"Invalid or duplicate image identifier: {name}")
            if grade not in range(len(LABELS)):
                raise ValueError(f"Invalid grade for {name}")
            if not (root / path).is_file():
                raise FileNotFoundError(root / path)
            rows[path] = grade
    if not rows:
        raise ValueError("Empty image manifest")
    return [(root / key, rows[key]) for key in sorted(rows)]


def aptos_splits(directory):
    rows = _read(directory / "train.csv", directory / "train_images",
                 "id_code", "diagnosis", ".png")
    if {label for _, label in rows} != set(range(len(LABELS))):
        raise ValueError("APTOS training requires all five grades")

    def split(samples, size):
        return train_test_split(samples, test_size=size, random_state=SEED,
                                stratify=[grade for _, grade in samples])

    train, remaining = split(rows, 0.30)
    val, test = split(remaining, 0.50)
    return {"train": train, "val": val, "test": test}


def split_info(splits):
    # Bind checkpoints to exact split membership, independently of mount paths.
    manifest = [(part, path.name, grade) for part, rows in splits.items()
                for path, grade in rows]
    return {
        "sha256": hashlib.sha256(json.dumps(manifest).encode()).hexdigest(),
        "counts": {part: len(rows) for part, rows in splits.items()},
        "seed": SEED,
    }


def held_out(directory, state):
    splits = aptos_splits(directory)
    if split_info(splits) != state["split"]:
        raise ValueError("APTOS split differs from the training checkpoint")
    return splits["test"]


def external_rows(manifest):
    """The only external data entry point. Paths are relative to this CSV."""
    return _read(manifest, manifest.parent, "path", "grade")


def balanced_weights(rows):
    counts = np.bincount([grade for _, grade in rows], minlength=len(LABELS))
    return {i: float(len(rows) / (len(LABELS) * n)) for i, n in enumerate(counts)}


def image_dataset(rows, cache=True):
    import tensorflow as tf

    def decode(path, grade):
        pixels = tf.numpy_function(lambda p: load_image(Path(p.decode())), [path], tf.float32)
        return tf.ensure_shape(pixels, [SIZE, SIZE, 3]), grade

    files = [str(path) for path, _ in rows]
    grades = [grade for _, grade in rows]
    dataset = tf.data.Dataset.from_tensor_slices((files, grades))
    # Cache after decoding but before shuffling or augmentation. No disk copies.
    images = dataset.map(decode, num_parallel_calls=2, deterministic=True)
    return images.cache() if cache else images


def train_batches(dataset, size, batch_size, epoch):
    import tensorflow as tf

    seed = SEED + epoch * 10
    layers = tf.keras.layers
    augment = tf.keras.Sequential([
        layers.RandomFlip("horizontal", seed=seed + 1),
        layers.RandomRotation(12 / 360, fill_mode="nearest", seed=seed + 2),
        layers.RandomZoom(0.05, fill_mode="nearest", seed=seed + 3),
        layers.RandomBrightness(0.06, value_range=(0, 255), seed=seed + 4),
    ])
    batches = dataset.shuffle(size, seed=seed, reshuffle_each_iteration=False).batch(batch_size)
    return batches.map(lambda x, y: (augment(x, training=True), y)).prefetch(1)
