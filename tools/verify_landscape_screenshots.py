"""Validate Phase 15.2 landscape runtime screenshots.

The captures are produced by Godot itself (windowed, real renderer) at the four
requested resolutions via `tools_capture_screenshots.gd -- --phase15-landscape`.
This checker verifies the contract that a human reviewer would check first:
every required frame exists at the exact resolution, is not blank, keeps visual
content in every horizontal band, and differs from the other frames.

Usage:
    python -m tools.verify_landscape_screenshots
"""

from __future__ import annotations

import json
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SHOTS = ROOT / "tools" / "screenshots"
REPORT = ROOT / "tools" / "reports" / "phase15_landscape_screenshots.json"

RESOLUTIONS = {
    "1280x720": (1280, 720),
    "1920x1080": (1920, 1080),
    "2340x1080": (2340, 1080),
    "2400x1080": (2400, 1080),
}

REQUIRED = [
    "main_menu.png",
    "collection.png",
    "deck_builder.png",
    "missions.png",
    "packs.png",
    "combat_start.png",
    "combat_units.png",
    "victory.png",
    "defeat.png",
]

MIN_STD = 8.0
MIN_UNIQUE = 500
MIN_BAND_STD = 5.0
MIN_PAIRWISE_DIFF = 2.0


def path_for(resolution: str, name: str) -> Path:
    return SHOTS / f"phase15_landscape_{resolution}_{name}"


def frame_stats(image: Image.Image) -> dict[str, float | int]:
    array = np.asarray(image.convert("RGB"), dtype=np.float32)
    height = array.shape[0]
    bands = []
    for start, end in ((0.0, 0.2), (0.2, 0.5), (0.5, 0.8), (0.8, 1.0)):
        band = array[int(height * start) : int(height * end)]
        bands.append(round(float(band.std()), 2))
    unique = int(np.unique(array.reshape(-1, 3), axis=0).shape[0])
    return {"std": round(float(array.std()), 2), "unique_colors": unique, "band_std": bands}


def main() -> int:
    failures: list[str] = []
    report: dict[str, dict[str, object]] = {}

    for resolution, expected_size in RESOLUTIONS.items():
        entries: dict[str, object] = {}
        arrays: dict[str, np.ndarray] = {}
        for name in REQUIRED:
            path = path_for(resolution, name)
            if not path.exists():
                failures.append(f"{path.name}: missing")
                continue
            with Image.open(path) as image:
                if image.size != expected_size:
                    failures.append(f"{path.name}: size {image.size} != {expected_size}")
                    continue
                stats = frame_stats(image)
                arrays[name] = np.asarray(image.convert("RGB"), dtype=np.float32)
            if stats["std"] < MIN_STD or stats["unique_colors"] < MIN_UNIQUE:
                failures.append(f"{path.name}: blank/low complexity ({stats})")
            if min(stats["band_std"]) < MIN_BAND_STD:
                failures.append(f"{path.name}: empty horizontal band ({stats['band_std']})")
            entries[name] = stats

        names = list(arrays)
        for i, first in enumerate(names):
            for second in names[i + 1 :]:
                diff = float(np.abs(arrays[first] - arrays[second]).mean())
                if diff < MIN_PAIRWISE_DIFF:
                    failures.append(f"{resolution}: {first} and {second} are identical (diff {diff:.2f})")
        entries["pairwise_min_diff"] = round(
            min(
                (
                    float(np.abs(arrays[a] - arrays[b]).mean())
                    for i, a in enumerate(names)
                    for b in names[i + 1 :]
                ),
                default=0.0,
            ),
            2,
        )
        report[resolution] = entries
        print(
            f"[{'OK' if not any(resolution in f for f in failures) else 'FAIL'}] "
            f"{resolution}: {len(names)}/{len(REQUIRED)} frames, "
            f"min diff={entries['pairwise_min_diff']}"
        )

    REPORT.parent.mkdir(parents=True, exist_ok=True)
    REPORT.write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding="utf-8")

    if failures:
        print(f"=== LANDSCAPE SCREENSHOT QA: FAIL ({len(failures)} failure(s)) ===")
        for failure in failures:
            print(" - " + failure)
        return 1
    total = len(RESOLUTIONS) * len(REQUIRED)
    print(f"=== LANDSCAPE SCREENSHOT QA: PASS ({total} shots, 0 failure(s)) ===")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
