"""One RGB input contract for the classifier and CAM model."""

from pathlib import Path

import cv2
import numpy as np

from .config import SIZE

BLACK_LEVEL = 7
SIGMA = 10.0
KERNEL = (61, 61)
cv2.setNumThreads(1)


def preprocess(rgb: np.ndarray) -> np.ndarray:
    """Return a 224 x 224 x 3 float32 RGB array on the 0..255 scale."""
    if rgb.dtype != np.uint8 or rgb.ndim != 3 or rgb.shape[2] != 3 or not rgb.size:
        raise ValueError("Expected a nonempty uint8 RGB image")
    mask = cv2.cvtColor(rgb, cv2.COLOR_RGB2GRAY) > BLACK_LEVEL
    x, y, w, h = cv2.boundingRect(mask.astype(np.uint8))
    if w and h:
        rgb = rgb[y:y + h, x:x + w]
    resized = cv2.resize(rgb, (SIZE, SIZE), interpolation=cv2.INTER_LINEAR_EXACT)
    pixels = resized.astype(np.float32)
    background = cv2.GaussianBlur(pixels, KERNEL, SIGMA, borderType=cv2.BORDER_REFLECT_101)
    # Both Keras applications include their own input rescaling.
    return np.clip(4.0 * (pixels - background) + 128.0, 0.0, 255.0)


def load_image(path: Path) -> np.ndarray:
    bgr = cv2.imread(str(path), cv2.IMREAD_COLOR)
    if bgr is None:
        raise ValueError(f"Unreadable image: {path}")
    return preprocess(cv2.cvtColor(bgr, cv2.COLOR_BGR2RGB))
