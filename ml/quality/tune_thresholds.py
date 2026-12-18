"""Print one CSV row per public sample image. Diagnostics go to stderr."""

import argparse
import csv
import sys
from dataclasses import asdict, fields
from pathlib import Path

import cv2

from quality_reference import Quality, analyze


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    folder = parser.parse_args().folder
    if not folder.is_dir():
        parser.error("Expected a folder of public sample images")

    columns = ["file", *(f.name for f in fields(Quality))]
    writer = csv.DictWriter(sys.stdout, fieldnames=columns)
    writer.writeheader()
    good_files = 0
    for path in sorted(folder.rglob("*")):
        if not path.is_file() or path.suffix.lower() not in {".jpg", ".jpeg", ".png", ".webp"}:
            continue
        name = path.relative_to(folder).as_posix()
        try:
            result = analyze(cv2.imread(str(path), cv2.IMREAD_UNCHANGED))
        except (ValueError, cv2.error) as exc:
            print(f"{name}: {exc}", file=sys.stderr)
            writer.writerow(dict(file=name, score=0, verdict="Retake", reason="invalidImage"))
            continue
        writer.writerow(dict(file=name, **asdict(result)))
        good_files += 1
    if not good_files:
        parser.error("No readable JPEG, PNG, or WebP images found")


if __name__ == "__main__":
    main()
