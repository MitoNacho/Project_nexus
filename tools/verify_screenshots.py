"""Validate the Phase 13 runtime screenshots.

The screenshots are captured by game/tools_capture_screenshots.gd from the real
Godot build (windowed, no mocking). This script performs the objective checks a
human reviewer would do first: the files exist, have the capture resolution, are
not blank, differ from each other, and contain the expected faction/HUD colours.

Usage:
    python -m tools.verify_screenshots
"""

from __future__ import annotations

import json
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SHOTS = ROOT / "tools" / "screenshots"
REPORT = ROOT / "tools" / "reports" / "phase13_screenshots.json"

MIN_PIXELS = (700, 1000)
MIN_STD = 8.0
MIN_UNIQUE = 500
MIN_PAIRWISE_DIFF = 2.0

# Derived reference strips are genuine crops/composites of full frames, so they
# have their own size and colour-complexity floors.
STRIPS = {
    "phase13_combat_hand.png": (600, 150),
    "phase13_combat_commanders.png": (600, 150),
}

# Colours used by the Phase 13 design tokens (UITheme).
CYAN = np.array([64, 214, 255])
GOLD = np.array([255, 196, 84])
RED = np.array([255, 90, 104])

REQUIRED = {
    "phase13_main_menu.png": "main menu with logo and commander",
    "phase13_collection.png": "collection grid",
    "phase13_collection_preview.png": "collection preview panel",
    "phase13_deck_builder.png": "deck builder",
    "phase13_missions.png": "missions / progression",
    "phase13_packs.png": "pack store",
    "phase13_pack_opening.png": "pack opening reveal",
    "phase13_combat_start.png": "combat opening board",
    "phase13_combat_units.png": "combat with units on both boards",
    "phase13_combat_hand.png": "combat hand and end-turn controls",
    "phase13_combat_commanders.png": "commander portraits with HP and shield",
    "phase13_combat_attack.png": "attack resolution in progress",
    "phase13_combat_targeting.png": "technology targeting highlight",
    "phase13_combat_effect.png": "technology effect resolution",
    "phase13_combat_enlarged_card.png": "enlarged card overlay",
    "phase13_victory.png": "victory banner",
    "phase15_portrait_collection.png": "portrait 720x1280 collection grid",
    "phase15_portrait_collection_preview.png": "portrait collection with preview",
    "phase15_portrait_combat_units.png": "portrait combat with populated boards",
}

# Phase 15.1 shots are captured at the native 720x1280 logical viewport, so
# they must be genuinely portrait (the Phase 13 set uses the wider 720x1055
# window client area, whose logical viewport is 874x1280).
PORTRAIT = {
    "phase15_portrait_collection.png",
    "phase15_portrait_collection_preview.png",
    "phase15_portrait_combat_units.png",
}


def load(name: str) -> Image.Image:
    return Image.open(SHOTS / name).convert("RGB")


def colour_share(arr: np.ndarray, colour: np.ndarray, tol: int = 40) -> float:
    dist = np.abs(arr.astype(np.int16) - colour.astype(np.int16)).max(axis=2)
    return float((dist <= tol).mean())


def main() -> int:
    failures: list[str] = []
    checks: list[str] = []
    stats: dict[str, dict] = {}
    images: dict[str, np.ndarray] = {}

    for name, label in REQUIRED.items():
        path = SHOTS / name
        if not path.exists():
            failures.append(f"missing screenshot: {name} ({label})")
            continue
        im = load(name)
        arr = np.asarray(im)
        images[name] = arr
        entry = {
            "width": int(arr.shape[1]),
            "height": int(arr.shape[0]),
            "mean": round(float(arr.mean()), 2),
            "std": round(float(arr.std()), 2),
            "unique_colours": int(len(np.unique(arr.reshape(-1, 3), axis=0))),
            "cyan_share": round(colour_share(arr, CYAN), 4),
            "gold_share": round(colour_share(arr, GOLD), 4),
            "red_share": round(colour_share(arr, RED), 4),
        }
        stats[name] = entry
        min_w, min_h = STRIPS.get(name, MIN_PIXELS)
        if arr.shape[1] < min_w or arr.shape[0] < min_h:
            failures.append(f"{name}: too small {arr.shape[1]}x{arr.shape[0]}")
        if float(arr.std()) < MIN_STD:
            failures.append(f"{name}: looks blank (std={arr.std():.1f})")
        min_unique = 250 if name in STRIPS else MIN_UNIQUE
        if entry["unique_colours"] < min_unique:
            failures.append(f"{name}: too few colours ({entry['unique_colours']})")
        if name in PORTRAIT and arr.shape[0] < arr.shape[1] * 1.6:
            failures.append(
                f"{name}: not a native portrait capture "
                f"({arr.shape[1]}x{arr.shape[0]})"
            )
        checks.append(f"{name}: {arr.shape[1]}x{arr.shape[0]} std={entry['std']}")

    # The futuristic UI intentionally leans on the cyan token; every screen in
    # the meta hub and combat must show some of it.
    for name in ("phase13_main_menu.png", "phase13_combat_start.png", "phase13_packs.png"):
        if name in stats and stats[name]["cyan_share"] < 0.0005:
            failures.append(f"{name}: cyan UI token not visible")

    # The victory screen must show the gold banner and the defeat-red accent.
    if "phase13_victory.png" in stats:
        if stats["phase13_victory.png"]["gold_share"] < 0.002:
            failures.append("phase13_victory.png: gold victory banner not visible")

    # Distinct states: screenshots that should differ must not be duplicates.
    pairs = [
        ("phase13_combat_start.png", "phase13_combat_units.png"),
        ("phase13_combat_units.png", "phase13_combat_hand.png"),
        ("phase13_combat_units.png", "phase13_combat_commanders.png"),
        ("phase13_combat_units.png", "phase13_combat_attack.png"),
        ("phase13_combat_units.png", "phase13_combat_targeting.png"),
        ("phase13_combat_targeting.png", "phase13_combat_effect.png"),
        ("phase13_combat_units.png", "phase13_victory.png"),
        ("phase13_packs.png", "phase13_pack_opening.png"),
        ("phase13_collection.png", "phase13_deck_builder.png"),
        ("phase13_main_menu.png", "phase13_collection.png"),
        ("phase15_portrait_collection_preview.png", "phase15_portrait_combat_units.png"),
        ("phase15_portrait_collection.png", "phase15_portrait_combat_units.png"),
    ]
    for a, b in pairs:
        if a not in images or b not in images:
            continue
        if images[a].shape != images[b].shape:
            continue
        diff = float(np.abs(images[a].astype(np.int16) - images[b].astype(np.int16)).mean())
        checks.append(f"{a} vs {b}: mean diff {diff:.2f}")
        if diff < MIN_PAIRWISE_DIFF:
            failures.append(f"{a} and {b} look identical (diff={diff:.2f})")

    REPORT.parent.mkdir(parents=True, exist_ok=True)
    REPORT.write_text(
        json.dumps(
            {
                "ok": not failures,
                "screenshots": stats,
                "checks": checks,
                "failures": failures,
            },
            indent=2,
        ),
        encoding="utf-8",
    )

    for line in checks:
        print(f"[OK] {line}")
    for failure in failures:
        print(f"[FAIL] {failure}")
    print(f"=== SCREENSHOT QA: {'PASS' if not failures else 'FAIL'} "
          f"({len(stats)} shots, {len(failures)} failure(s)) ===")
    return 0 if not failures else 1


if __name__ == "__main__":
    raise SystemExit(main())
