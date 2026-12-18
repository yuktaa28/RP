"""The mobile input contract needs no dataset or network access to test."""

import cv2
import numpy as np
import pytest

from training.preprocess import load_image, preprocess


def test_synthetic_rgb_contract(tmp_path):
    rgb = np.full((83, 123, 3), [160, 80, 35], dtype=np.uint8)
    rgb[35:48, 47:62, 0] = 10
    framed = np.pad(rgb, ((9, 17), (12, 13), (0, 0)))
    path = tmp_path / "synthetic.png"
    assert cv2.imwrite(str(path), framed[:, :, ::-1])

    pixels = load_image(path)
    assert pixels.shape == (224, 224, 3)
    assert pixels.dtype == np.float32
    assert 0 <= pixels.min() < pixels.max() <= 255
    np.testing.assert_array_equal(pixels, preprocess(rgb))
    np.testing.assert_allclose(pixels[:, :, 1:], 128, atol=0.001)


def test_black_frame_is_finite_and_wrong_format_is_rejected():
    np.testing.assert_array_equal(preprocess(np.zeros((8, 8, 3), np.uint8)), 128)
    with pytest.raises(ValueError):
        preprocess(np.zeros((8, 8), np.uint8))
