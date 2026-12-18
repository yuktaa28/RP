"""Exercise the tuning tool using synthetic images without any patient data."""

import csv
import io
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

import cv2
import numpy as np


class TuningTest(unittest.TestCase):
    def test_folder_metrics_and_retake_reasons(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            field = np.zeros((640, 800), dtype=np.uint8)
            cv2.circle(field, (400, 320), 280, 145, -1)
            for y in range(200, 441, 30):
                cv2.line(field, (240, 320), (580, y), 55, 4)
            for name, pixels in {
                "normal.png": field,
                "blur.png": cv2.GaussianBlur(field, (31, 31), 8),
                "dark.png": field // 4,
                "white.png": np.full_like(field, 255),
                "gray,flat.png": np.full_like(field, 128),
            }.items():
                self.assertTrue(cv2.imwrite(str(root / name), pixels))
            (root / "invalid.jpg").write_bytes(b"invalid")
            tool = Path(__file__).with_name("tune_thresholds.py")
            run = subprocess.run(
                [sys.executable, tool, folder], check=True, capture_output=True, text=True
            )

        rows = {row["file"]: row for row in csv.DictReader(io.StringIO(run.stdout))}
        self.assertEqual(
            {name: row["reason"] for name, row in rows.items()},
            {
                "normal.png": "good",
                "blur.png": "blurry",
                "dark.png": "tooDark",
                "white.png": "overexposed",
                "gray,flat.png": "noFundus",
                "invalid.jpg": "invalidImage",
            },
        )
        self.assertGreater(
            float(rows["normal.png"]["blur_variance"]),
            float(rows["blur.png"]["blur_variance"]),
        )
        for row in rows.values():
            self.assertEqual(row["verdict"] == "Good", int(row["score"]) >= 60)
