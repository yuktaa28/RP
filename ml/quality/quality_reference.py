"""OpenCV reference for the offline RetinaPulse image-quality heuristic."""

from dataclasses import dataclass
from math import floor, hypot, inf, pi, sqrt

import cv2
import numpy as np

# Keep these prototype limits in sync with mobile's quality_config.dart.
MAX_PIXELS = 16_000_000
LONG_SIDE = 512
BACKGROUND_QUANTILE = 0.05
MIN_CONTRAST = 18
MIN_CANDIDATE_AREA = 0.01
MIN_CIRCULARITY = 0.72
MAX_BOX_FILL = 0.92
MIN_AREA_RATIO = 0.26
MAX_CENTER_OFFSET = 0.15
MIN_BRIGHTNESS = 48
MAX_BRIGHTNESS = 210
BLACK_BIN = 18
WHITE_BIN = 245
MAX_BLACK_FRACTION = 0.35
MAX_WHITE_FRACTION = 0.20
MIN_LAPLACIAN_VARIANCE = 40
PASSING_SCORE = 60


@dataclass(frozen=True)
class Quality:
    blur_variance: float
    mean_brightness: float
    black_fraction: float
    white_fraction: float
    area_ratio: float
    circularity: float
    box_fill: float
    center_offset: float
    score: int
    verdict: str
    reason: str


def _resize(image):
    """Match Dart image's average interpolation over integer source boxes."""
    h, w = image.shape[:2]
    if h * w > MAX_PIXELS:
        raise ValueError("Image exceeds the pixel limit")
    if max(w, h) <= LONG_SIDE:
        return image
    scale = LONG_SIDE / max(w, h)
    rows = max(1, floor(h * scale + 0.5))
    cols = max(1, floor(w * scale + 0.5))
    y = (np.arange(rows + 1) * (h / rows)).astype(int)
    x = (np.arange(cols + 1) * (w / cols)).astype(int)
    inv = 1.0 / (np.diff(y)[:, None] * np.diff(x))
    out = np.empty((rows, cols, image.shape[2]), np.uint8)
    for c in range(image.shape[2]):
        integral = cv2.integral(image[:, :, c], sdepth=cv2.CV_64F)
        sums = np.diff(np.diff(integral[np.ix_(y, x)], axis=0), axis=1)
        out[:, :, c] = sums * inv
    return out


def _largest_blob(gray):
    hist = np.bincount(gray.ravel(), minlength=256)
    background = np.searchsorted(hist.cumsum(), gray.size * BACKGROUND_QUANTILE)
    _, binary = cv2.threshold(gray, int(background) + MIN_CONTRAST, 1, cv2.THRESH_BINARY)
    count, labels, stats, _ = cv2.connectedComponentsWithStats(binary, connectivity=4)
    if count == 1:
        return np.zeros_like(gray)
    winner = 1 + stats[1:, cv2.CC_STAT_AREA].argmax()
    # Flood only the outside, retaining dark vessels as part of the field.
    padded = np.pad((labels == winner).astype(np.uint8), 1)
    cv2.floodFill(padded, None, (0, 0), 2)
    return (padded[1:-1, 1:-1] != 2).astype(np.uint8)


def _circularity(mask, area):
    if not area:
        return 0.0
    p = np.pad(mask, 1)
    axial = np.count_nonzero(np.diff(p, axis=0)) + np.count_nonzero(np.diff(p, axis=1))
    diagonal = np.count_nonzero(p[1:, 1:] != p[:-1, :-1])
    diagonal += np.count_nonzero(p[1:, :-1] != p[:-1, 1:])
    perimeter = pi / 8 * (axial + diagonal / sqrt(2))
    return min(1.0, 4 * pi * area / perimeter**2)


def analyze(image: np.ndarray) -> Quality:
    """Measure a decoded OpenCV image (grayscale, BGR, or BGRA)."""
    if image is None or not image.size:
        raise ValueError("Cannot decode image")
    if image.dtype == np.uint16:
        image = (image >> 8).astype(np.uint8)
    if image.ndim == 2:
        image = cv2.cvtColor(image, cv2.COLOR_GRAY2BGR)
    image = _resize(image)
    # Integer BT.601 weights match the mobile rounding convention.
    b, g, r = cv2.split(image[:, :, :3].astype(np.int32))
    gray = (299 * r + 587 * g + 114 * b + 500) // 1000
    if image.shape[2] == 4:
        gray = gray * image[:, :, 3] // 255
    gray = gray.astype(np.uint8)

    mask = _largest_blob(gray)
    area = cv2.countNonZero(mask)
    ratio = area / gray.size
    candidate = ratio >= MIN_CANDIDATE_AREA
    circularity = _circularity(mask, area)
    _, _, w, h = cv2.boundingRect(mask)
    fill = area / (w * h) if area else 0.0
    moments = cv2.moments(mask)
    dx = (moments["m10"] / area + 0.5) / gray.shape[1] - 0.5 if area else 0.0
    dy = (moments["m01"] / area + 0.5) / gray.shape[0] - 0.5 if area else 0.0
    offset = hypot(dx, dy)

    cross = cv2.getStructuringElement(cv2.MORPH_CROSS, (3, 3))
    interior = cv2.erode(mask, cross, borderType=cv2.BORDER_CONSTANT, borderValue=0)
    lap = cv2.Laplacian(gray, cv2.CV_64F)[interior != 0]
    variance = float(lap.var()) if lap.size else 0.0

    pixels = gray[mask != 0] if candidate else gray.ravel()
    hist = np.bincount(pixels, minlength=256)
    mean = float(pixels.mean())
    black = int(hist[: BLACK_BIN + 1].sum())
    white = int(hist[WHITE_BIN:].sum())
    dark = min(mean / MIN_BRIGHTNESS, MAX_BLACK_FRACTION * pixels.size / black if black else inf)
    bright = min(
        (255 - mean) / (255 - MAX_BRIGHTNESS),
        MAX_WHITE_FRACTION * pixels.size / white if white else inf,
    )
    shape = candidate and circularity >= MIN_CIRCULARITY and fill <= MAX_BOX_FILL
    framing = min(ratio / MIN_AREA_RATIO, MAX_CENTER_OFFSET / offset if offset else inf)
    focus = variance / MIN_LAPLACIAN_VARIANCE
    if dark < 1:
        reason = "tooDark"
    elif bright < 1:
        reason = "overexposed"
    elif not shape:
        reason = "noFundus"
    elif framing < 1:
        reason = "framing"
    elif focus < 1:
        reason = "blurry"
    else:
        reason = "good"

    score = min(100, floor(PASSING_SCORE * min(dark, bright, framing, focus))) if shape else 0
    return Quality(
        variance, mean, black / pixels.size, white / pixels.size,
        ratio, circularity, fill, offset, score,
        "Good" if reason == "good" else "Retake", reason,
    )
