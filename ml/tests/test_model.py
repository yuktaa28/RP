"""Check both offline architectures and the CAM calculation without downloads."""

import numpy as np
import pytest
import tensorflow as tf
from tensorflow import keras

from training import config as cfg
from training.export_tflite import inference_model
from training.model import build_model, compile_phase


@pytest.mark.parametrize("name,channels", [("mobilenetv3small", 576), ("efficientnetb0", 1280)])
def test_cam_head_and_fine_tuning(name, channels):
    cfg.seed_runtime()
    model = build_model(name, weights=None)
    backbone = next(layer for layer in model.layers if isinstance(layer, keras.Model))
    compile_phase(model, "frozen")
    assert not backbone.trainable_weights
    compile_phase(model, "fine")
    assert backbone.trainable_weights
    for i, layer in enumerate(backbone.layers):
        if i < len(backbone.layers) - cfg.TOP_LAYERS or isinstance(layer, keras.layers.BatchNormalization):
            assert not layer.trainable

    feature_tensor = model.get_layer("feature_maps").output
    assert tuple(feature_tensor.shape) == (None, 7, 7, channels)
    # Exercise the head with nonconstant activations independent of pretraining.
    features = np.random.default_rng(cfg.SEED).random((1, 7, 7, channels), dtype=np.float32)
    weights, bias = model.get_layer("classifier").get_weights()
    logits = (features @ weights).mean(axis=(1, 2)) + bias
    head = keras.Model(feature_tensor, model.output)
    np.testing.assert_allclose(head(features), tf.nn.softmax(logits), atol=1e-6)


def test_export_restores_mixed_precision_normalization(tmp_path):
    cfg.seed_runtime()
    x = keras.Input((3,))
    norm = keras.layers.Normalization(dtype="mixed_float16")
    sample = np.array([[0.1, 0.2, 0.4], [0.3, 0.6, 0.8]], dtype=np.float32)
    norm.adapt(sample)
    model = keras.Model(x, norm(x))
    path = tmp_path / "normalization.keras"
    model.save(path)
    converted = inference_model(model, path)
    assert converted(sample).dtype == tf.float32
    np.testing.assert_allclose(converted(sample), model(sample), atol=0.005)
