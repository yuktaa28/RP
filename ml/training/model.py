"""A spatial feature tensor followed directly by pooling and a linear classifier."""

import json

from tensorflow import keras

from .config import LABELS, LEARNING_RATES, SIZE, TOP_LAYERS


def build_model(name, weights="imagenet"):
    factory = {
        "mobilenetv3small": keras.applications.MobileNetV3Small,
        "efficientnetb0": keras.applications.EfficientNetB0,
    }[name]
    backbone = factory(include_top=False, input_shape=(SIZE, SIZE, 3), weights=weights)
    inputs = keras.Input((SIZE, SIZE, 3), dtype="float32", name="rgb")
    # Keep batch statistics fixed even when the last convolutional layers train.
    x = backbone(inputs, training=False)
    features = keras.layers.Activation("linear", dtype="float32", name="feature_maps")(x)
    pooled = keras.layers.GlobalAveragePooling2D(dtype="float32", name="gap")(features)
    probs = keras.layers.Dense(len(LABELS), activation="softmax", dtype="float32",
                               name="classifier")(pooled)
    return keras.Model(inputs, probs, name=name)


def compile_phase(model, phase):
    backbone = next(layer for layer in model.layers if isinstance(layer, keras.Model))
    backbone.trainable = phase == "fine"
    if backbone.trainable:
        for i, layer in enumerate(backbone.layers):
            layer.trainable = (i >= len(backbone.layers) - TOP_LAYERS
                               and not isinstance(layer, keras.layers.BatchNormalization))
    model.compile(
        optimizer=keras.optimizers.Adam(LEARNING_RATES[phase]),
        loss=keras.losses.SparseCategoricalCrossentropy(),
        metrics=["accuracy"],
        jit_compile=False,
    )


def load_best(root):
    folder = root / "checkpoints"
    state = json.loads((folder / "state.json").read_text())
    if not state["complete"]:
        raise ValueError("Finish training before using the held-out set")
    model = keras.models.load_model(folder / state["best"], compile=False)
    return model, state
