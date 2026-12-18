"""Export two dynamic-range TFLite graphs and compare with held-out Keras predictions."""

import json
import tempfile

import numpy as np
import tensorflow as tf
from tensorflow import keras

from . import config as cfg
from .data import held_out
from .model import load_best
from .preprocess import load_image


def inference_model(model, checkpoint):
    # Preserve the saved graph, including the pretrained input normalization.
    # TFLite needs float32 activations even when training used mixed precision.
    def float_layer(layer):
        options = layer.get_config()
        if "dtype" in options:
            options["dtype"] = "float32"
        return type(layer).from_config(options)

    clone = keras.models.clone_model(model, clone_function=float_layer, recursive=True)
    # Loading from disk also refreshes EfficientNet's normalization constants.
    clone.load_weights(checkpoint)
    return clone


def convert(model):
    with tempfile.TemporaryDirectory() as folder:
        model.export(folder, verbose=False)
        converter = tf.lite.TFLiteConverter.from_saved_model(folder)
        # No representative dataset. Quantize eligible weights, keep float I/O.
        converter.optimizations = [tf.lite.Optimize.DEFAULT]
        return converter.convert()


def runner(content):
    lite = tf.lite.Interpreter(model_content=content, num_threads=2)
    lite.allocate_tensors()
    source, = lite.get_input_details()
    target, = lite.get_output_details()
    if source["dtype"] != np.float32 or target["dtype"] != np.float32:
        raise ValueError("Expected float32 TFLite input and output")
    if not any(t["dtype"] == np.int8 for t in lite.get_tensor_details()):
        raise ValueError("No quantized weights in exported model")

    def predict(image):
        lite.set_tensor(source["index"], image)
        lite.invoke()
        value = lite.get_tensor(target["index"])
        if not np.isfinite(value).all():
            raise ValueError("Non-finite TFLite result")
        return value

    return predict


def verify(model, classifier, cam, rows):
    indices = np.random.default_rng(cfg.SEED).choice(len(rows), cfg.VERIFY_COUNT, replace=False)
    images = np.stack([load_image(rows[i][0]) for i in indices])
    expected = model.predict(images, batch_size=cfg.BATCH, verbose=0)
    predict = runner(classifier)
    actual = np.concatenate([predict(image[None]) for image in images])
    if actual.shape != expected.shape or not np.isfinite(expected).all():
        raise ValueError("Invalid classifier comparison")
    np.testing.assert_allclose(actual.sum(axis=1), 1.0, atol=1e-4)
    maps = runner(cam)(images[:1])
    if maps.shape[1:] != tuple(model.get_layer("feature_maps").output.shape[1:]):
        raise ValueError("Unexpected CAM output shape")
    matches = int(np.sum(actual.argmax(axis=1) == expected.argmax(axis=1)))
    return {
        "images": len(images), "seed": cfg.SEED,
        "max_absolute_probability_difference": float(np.max(np.abs(expected - actual))),
        "top1_matches": matches, "agreement_rate": matches / len(images),
        "cam_output_shape": list(maps.shape), "disclaimer": cfg.DISCLAIMER,
    }


def main():
    args = cfg.parser(__doc__).parse_args()
    cfg.seed_runtime()
    model, state = load_best(args.output_dir)
    rows = held_out(args.data_dir, state)
    if len(rows) < cfg.VERIFY_COUNT:
        raise ValueError(f"Verification requires at least {cfg.VERIFY_COUNT} held-out images")
    inference = inference_model(model, args.output_dir / "checkpoints" / state["best"])
    cam_model = keras.Model(inference.inputs, inference.get_layer("feature_maps").output)
    classifier, cam = convert(inference), convert(cam_model)
    stats = verify(model, classifier, cam, rows)
    stats.update(model=state["settings"]["model"], checkpoint=state["best"],
                 training_split=state["split"], initialization=state["settings"]["weights"])
    folder = args.output_dir / "export"
    folder.mkdir(parents=True, exist_ok=True)
    (folder / "retinapulse.tflite").write_bytes(classifier)
    (folder / "retinapulse_cam.tflite").write_bytes(cam)
    np.save(folder / "cam_weights.npy", inference.get_layer("classifier").kernel.numpy())
    (folder / "labels.txt").write_text("\n".join(cfg.LABELS) + "\n")
    cfg.write_json(args.output_dir / "reports" / "tflite_verification.json", stats)
    print(json.dumps(stats, indent=2))


if __name__ == "__main__":
    main()
