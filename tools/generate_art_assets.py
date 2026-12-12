"""Generate the original PROJECT NEXUS art set procedurally.

All assets are created from deterministic vector/raster primitives so the game
never depends on copyrighted third-party artwork. Re-running the tool with the
same seeds produces identical files.

Usage:
    python -m tools.generate_art_assets

Outputs:
    game/assets/backgrounds/*.png
    game/assets/ui/*.png
    game/assets/cards/art_<faction>_<type>.png
    game/assets/cards/art_<card_id>.png
"""

from __future__ import annotations

import json
import math
import os
import random

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GAME = os.path.join(ROOT, "game")
ASSETS = os.path.join(GAME, "assets")
CARDS_JSON = os.path.join(GAME, "data", "cards", "core_set.json")
FONT_BOLD = os.path.join(ASSETS, "fonts", "Rajdhani-Bold.ttf")
FONT_SEMI = os.path.join(ASSETS, "fonts", "Rajdhani-SemiBold.ttf")

FACTIONS = {
    "UNE": {
        "primary": (70, 140, 230),
        "secondary": (180, 215, 255),
        "accent": (255, 88, 96),
        "dark": (8, 18, 34),
    },
    "XENOS": {
        "primary": (120, 235, 70),
        "secondary": (190, 90, 235),
        "accent": (255, 70, 90),
        "dark": (10, 22, 12),
    },
    "NEXUS": {
        "primary": (60, 230, 245),
        "secondary": (70, 120, 255),
        "accent": (235, 250, 255),
        "dark": (6, 20, 28),
    },
    "NEUTRAL": {
        "primary": (205, 215, 230),
        "secondary": (120, 140, 170),
        "accent": (255, 205, 110),
        "dark": (14, 16, 22),
    },
}


# ---------------------------------------------------------------------------
# Low-level helpers
# ---------------------------------------------------------------------------

def ensure_dirs() -> None:
    for rel in ("backgrounds", "ui", "cards", "icons"):
        os.makedirs(os.path.join(ASSETS, rel), exist_ok=True)


def _stops(stops):
    """Return a sorted list of (position, color) tuples."""
    return sorted(stops, key=lambda s: s[0])


def linear_gradient(w: int, h: int, stops, horizontal: bool = False) -> Image.Image:
    stops = _stops(stops)
    n = w if horizontal else h
    axis = np.linspace(0.0, 1.0, n)
    out = np.zeros((n, 3), dtype=np.float32)
    for i in range(len(stops) - 1):
        p0, c0 = stops[i]
        p1, c1 = stops[i + 1]
        m = (axis >= p0) & (axis <= p1)
        if not np.any(m):
            continue
        t = (axis[m] - p0) / max(1e-6, (p1 - p0))
        for c in range(3):
            out[m, c] = c0[c] + (c1[c] - c0[c]) * t
    if horizontal:
        arr = np.repeat(out[None, :, :], h, axis=0)
    else:
        arr = np.repeat(out[:, None, :], w, axis=1)
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGB")


def radial_light(w: int, h: int, center, radius: float, color, power: float = 2.2) -> Image.Image:
    """Return an additive light layer (RGB)."""
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    cx, cy = center
    d = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2) / max(1.0, radius)
    fall = np.clip(1.0 - d, 0.0, 1.0) ** power
    arr = np.zeros((h, w, 3), dtype=np.float32)
    for c in range(3):
        arr[..., c] = fall * color[c]
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGB")


def screen(base: Image.Image, layer: Image.Image) -> Image.Image:
    return ImageChops.screen(base.convert("RGB"), layer.convert("RGB"))


def add_glow(base: Image.Image, layer: Image.Image, blur: int = 16, opacity: float = 0.9) -> Image.Image:
    glow = layer.filter(ImageFilter.GaussianBlur(blur))
    out = screen(base, glow)
    if opacity < 1.0:
        out = Image.blend(base, out, opacity)
    return out


def nebula(img: Image.Image, seed: int, colors, count: int = 7) -> Image.Image:
    rng = random.Random(seed)
    w, h = img.size
    cloud = Image.new("RGB", (w, h), (0, 0, 0))
    d = ImageDraw.Draw(cloud)
    for _ in range(count):
        cx = rng.uniform(-0.1, 1.1) * w
        cy = rng.uniform(-0.1, 1.1) * h
        rx = rng.uniform(0.12, 0.42) * w
        ry = rx * rng.uniform(0.45, 1.0)
        col = rng.choice(colors)
        strength = rng.uniform(0.18, 0.5)
        c = tuple(int(v * strength) for v in col)
        d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=c)
    cloud = cloud.filter(ImageFilter.GaussianBlur(max(w, h) // 14))
    return screen(img, cloud)


def starfield(img: Image.Image, seed: int, count: int = 260, bright: float = 1.0) -> Image.Image:
    rng = random.Random(seed)
    w, h = img.size
    stars = Image.new("RGB", (w, h), (0, 0, 0))
    d = ImageDraw.Draw(stars)
    for _ in range(count):
        x = rng.uniform(0, w)
        y = rng.uniform(0, h)
        r = rng.choice([0, 0, 0, 1, 1, 2, 3])
        b = int(rng.uniform(60, 230) * bright)
        tint = rng.choice([(b, b, b), (b * 0.75, b * 0.9, b), (b, b * 0.92, b * 0.8)])
        d.ellipse([x - r, y - r, x + r, y + r], fill=tuple(int(v) for v in tint))
        if r >= 2 and rng.random() < 0.15:
            d.line([x - r * 6, y, x + r * 6, y], fill=(int(b * 0.55),) * 3, width=1)
    stars = stars.filter(ImageFilter.GaussianBlur(0.6))
    return screen(img, stars)


def scanlines(img: Image.Image, alpha: int = 18, spacing: int = 4) -> Image.Image:
    w, h = img.size
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for y in range(0, h, spacing):
        d.line([0, y, w, y], fill=(0, 0, 0, alpha))
    return Image.alpha_composite(img.convert("RGBA"), layer).convert("RGB")


def grid(img: Image.Image, color, alpha: int = 26, step: int = 40, skew: float = 0.0) -> Image.Image:
    w, h = img.size
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for x in range(-h, w + h, step):
        d.line([x, 0, x + h * skew, h], fill=(*color, alpha), width=1)
    for y in range(0, h, step):
        d.line([0, y, w, y], fill=(*color, alpha), width=1)
    return Image.alpha_composite(img.convert("RGBA"), layer).convert("RGB")


def hex_pattern(img: Image.Image, color, alpha: int = 22, radius: int = 34) -> Image.Image:
    w, h = img.size
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    dx = radius * 1.5
    dy = radius * math.sqrt(3)
    for row in range(-1, int(h / dy) + 2):
        for col in range(-1, int(w / dx) + 2):
            cx = col * dx
            cy = row * dy + (dy / 2 if col % 2 else 0)
            pts = [
                (cx + radius * math.cos(math.radians(60 * i)),
                 cy + radius * math.sin(math.radians(60 * i)))
                for i in range(6)
            ]
            d.polygon(pts, outline=(*color, alpha))
    return Image.alpha_composite(img.convert("RGBA"), layer).convert("RGB")


def vignette(img: Image.Image, strength: float = 0.55) -> Image.Image:
    w, h = img.size
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    nx = (xx / w - 0.5) * 2
    ny = (yy / h - 0.5) * 2
    r = np.sqrt(nx * nx + ny * ny) / math.sqrt(2)
    mask = np.clip((r - 0.28) / 0.72, 0, 1) * strength
    arr = np.asarray(img.convert("RGB")).astype(np.float32)
    arr *= (1.0 - mask[..., None])
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGB")


def soft_frame(img: Image.Image, color=(40, 210, 255), alpha: int = 70) -> Image.Image:
    w, h = img.size
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    m = 10
    d.rectangle([m, m, w - m, h - m], outline=(*color, alpha), width=2)
    c = 34
    for (x, y, sx, sy) in [
        (m, m, 1, 1), (w - m, m, -1, 1), (m, h - m, 1, -1), (w - m, h - m, -1, -1)
    ]:
        d.line([x, y, x + c * sx, y], fill=(*color, min(255, alpha * 3)), width=3)
        d.line([x, y, x, y + c * sy], fill=(*color, min(255, alpha * 3)), width=3)
    return Image.alpha_composite(img.convert("RGBA"), layer).convert("RGB")


def gradient_text(img: Image.Image, xy, text, font, top_color, bottom_color, spacing=0) -> Image.Image:
    """Paste text with a vertical gradient and manual letter spacing."""
    measure = ImageDraw.Draw(Image.new("RGBA", (8, 8)))
    bbox = measure.textbbox((0, 0), text, font=font)
    th = bbox[3] - bbox[1]
    if spacing <= 0:
        tw = bbox[2] - bbox[0]
    else:
        tw = int(sum(measure.textlength(ch, font=font) for ch in text) + spacing * max(0, len(text) - 1))
    mask = Image.new("L", (max(1, tw + 8), max(1, th + 8)), 0)
    md = ImageDraw.Draw(mask)
    if spacing <= 0:
        md.text((4 - bbox[0], 4 - bbox[1]), text, font=font, fill=255)
    else:
        x = 4
        for ch in text:
            md.text((x - bbox[0], 4 - bbox[1]), ch, font=font, fill=255)
            x += int(measure.textlength(ch, font=font) + spacing)
    grad = linear_gradient(mask.width, mask.height, [(0.0, top_color), (1.0, bottom_color)])
    colored = Image.new("RGBA", mask.size, (0, 0, 0, 0))
    colored.paste(grad, (0, 0), mask)
    out = img.copy()
    out.alpha_composite(colored, (int(xy[0]), int(xy[1])))
    return out


# ---------------------------------------------------------------------------
# Silhouette art primitives
# ---------------------------------------------------------------------------

def ship(draw: ImageDraw.ImageDraw, x: float, y: float, s: float, hull, rim, accent, flip=1):
    """Angular capital ship seen from the side."""
    pts = [
        (x + flip * -90 * s, y),
        (x + flip * -46 * s, y + 8 * s),
        (x + flip * -18 * s, y + 22 * s),
        (x + flip * 60 * s, y + 26 * s),
        (x + flip * 96 * s, y + 10 * s),
        (x + flip * 52 * s, y - 6 * s),
        (x + flip * 18 * s, y - 12 * s),
        (x + flip * -38 * s, y - 8 * s),
    ]
    draw.polygon(pts, fill=hull)
    draw.line(pts + [pts[0]], fill=rim, width=max(1, int(2 * s)))
    # superstructure
    draw.polygon([
        (x + flip * -20 * s, y - 10 * s),
        (x + flip * 4 * s, y - 34 * s),
        (x + flip * 26 * s, y - 10 * s),
    ], fill=hull)
    draw.line([(x + flip * 4 * s, y - 34 * s), (x + flip * 4 * s, y - 14 * s)], fill=rim, width=1)
    # engine glow
    ex0, ex1 = sorted((x + flip * -96 * s, x + flip * -70 * s))
    draw.ellipse([ex0, y - 9 * s, ex1, y + 9 * s], fill=accent)
    # running lights
    for i in range(4):
        px = x + flip * (-40 + 24 * i) * s
        draw.ellipse([px - 1.5 * s, y + 4 * s, px + 1.5 * s, y + 7 * s], fill=(220, 245, 255))


def soldier(draw: ImageDraw.ImageDraw, x: float, y: float, s: float, hull, rim, visor):
    """Armoured trooper silhouette (bust)."""
    draw.ellipse([x - 13 * s, y - 34 * s, x + 13 * s, y - 6 * s], fill=hull)
    draw.polygon([
        (x - 17 * s, y - 10 * s), (x + 17 * s, y - 10 * s),
        (x + 28 * s, y + 32 * s), (x - 28 * s, y + 32 * s),
    ], fill=hull)
    draw.line([(x - 12 * s, y - 26 * s), (x + 12 * s, y - 26 * s)], fill=visor, width=max(2, int(4 * s)))
    draw.line([(x - 16 * s, y - 8 * s), (x + 16 * s, y - 8 * s)], fill=rim, width=max(1, int(2 * s)))
    draw.line([(x - 22 * s, y + 6 * s), (x - 6 * s, y + 30 * s)], fill=rim, width=1)
    draw.line([(x + 22 * s, y + 6 * s), (x + 6 * s, y + 30 * s)], fill=rim, width=1)
    draw.ellipse([x - 4 * s, y + 4 * s, x + 4 * s, y + 12 * s], outline=visor, width=max(1, int(2 * s)))


def creature(draw: ImageDraw.ImageDraw, x: float, y: float, s: float, hull, rim, eye):
    """Alien swarm creature silhouette."""
    body = [
        (x, y - 34 * s), (x + 22 * s, y - 20 * s), (x + 34 * s, y + 4 * s),
        (x + 20 * s, y + 30 * s), (x - 20 * s, y + 30 * s),
        (x - 34 * s, y + 4 * s), (x - 22 * s, y - 20 * s),
    ]
    draw.polygon(body, fill=hull)
    draw.line(body + [body[0]], fill=rim, width=max(1, int(2 * s)))
    # mandibles / claws
    for side in (-1, 1):
        draw.line([
            (x + side * 18 * s, y + 8 * s),
            (x + side * 42 * s, y + 18 * s),
            (x + side * 30 * s, y + 34 * s),
        ], fill=hull, width=max(3, int(5 * s)))
        draw.line([
            (x + side * 42 * s, y + 18 * s),
            (x + side * 30 * s, y + 34 * s),
        ], fill=rim, width=max(1, int(2 * s)))
    # legs
    for i in range(3):
        for side in (-1, 1):
            sx = x + side * (10 + i * 7) * s
            draw.line([(sx, y + 18 * s), (sx + side * 16 * s, y + 40 * s)], fill=rim, width=1)
    # eyes
    for ex, ey in [(-10, -12), (10, -12), (0, -20)]:
        draw.ellipse([x + (ex - 5) * s, y + (ey - 4) * s, x + (ex + 5) * s, y + (ey + 4) * s], fill=eye)


def drone(draw: ImageDraw.ImageDraw, x: float, y: float, s: float, hull, rim, core):
    """Geometric AI drone."""
    pts = [
        (x + (math.cos(math.radians(60 * i)) * 34 * s),
         y + (math.sin(math.radians(60 * i)) * 34 * s)) for i in range(6)
    ]
    draw.polygon(pts, fill=hull)
    draw.line(pts + [pts[0]], fill=rim, width=max(1, int(2 * s)))
    draw.ellipse([x - 10 * s, y - 10 * s, x + 10 * s, y + 10 * s], fill=core)
    draw.ellipse([x - 44 * s, y - 10 * s, x + 44 * s, y + 10 * s], outline=rim, width=1)
    # wings
    draw.line([(x - 30 * s, y - 18 * s), (x - 56 * s, y - 30 * s)], fill=rim, width=max(1, int(2 * s)))
    draw.line([(x + 30 * s, y - 18 * s), (x + 56 * s, y - 30 * s)], fill=rim, width=max(1, int(2 * s)))


def tower(draw: ImageDraw.ImageDraw, x: float, y: float, s: float, hull, rim, beam):
    draw.polygon([
        (x - 22 * s, y + 40 * s), (x - 12 * s, y - 30 * s),
        (x + 12 * s, y - 30 * s), (x + 22 * s, y + 40 * s),
    ], fill=hull)
    draw.line([(x - 12 * s, y - 30 * s), (x + 12 * s, y - 30 * s)], fill=rim, width=max(1, int(2 * s)))
    draw.ellipse([x - 16 * s, y - 40 * s, x + 16 * s, y - 12 * s], outline=beam, width=max(1, int(2 * s)))
    draw.line([(x, y - 40 * s), (x, y - 90 * s)], fill=beam, width=max(1, int(3 * s)))
    draw.ellipse([x - 5 * s, y - 96 * s, x + 5 * s, y - 86 * s], fill=beam)


def organic_hive(draw: ImageDraw.ImageDraw, x: float, y: float, s: float, hull, rim, glow):
    blobs = [
        (0, -10, 44, 38), (-26, 12, 30, 24), (28, 14, 28, 22),
        (-12, 30, 26, 20), (16, 32, 30, 18),
    ]
    for bx, by, rx, ry in blobs:
        draw.ellipse([x + (bx - rx) * s, y + (by - ry) * s, x + (bx + rx) * s, y + (by + ry) * s], fill=hull)
    draw.arc([x - 44 * s, y - 40 * s, x + 44 * s, y + 20 * s], 200, 340, fill=rim, width=max(1, int(2 * s)))
    for i in range(7):
        a = math.radians(i * 51)
        px = x + math.cos(a) * 30 * s
        py = y + math.sin(a) * 20 * s
        draw.ellipse([px - 4 * s, py - 4 * s, px + 4 * s, py + 4 * s], fill=glow)
    # tendrils
    for i in range(6):
        a = math.radians(i * 60 + 10)
        draw.line([(x, y + 20 * s), (x + math.cos(a) * 58 * s, y + 50 * s + math.sin(a) * 10 * s)],
                  fill=rim, width=1)


def reticle(draw: ImageDraw.ImageDraw, x: float, y: float, r: float, color, width=2):
    draw.ellipse([x - r, y - r, x + r, y + r], outline=color, width=width)
    for a in (0, 90, 180, 270):
        rad = math.radians(a)
        draw.line([(x + math.cos(rad) * (r - 8), y + math.sin(rad) * (r - 8)),
                   (x + math.cos(rad) * (r + 6), y + math.sin(rad) * (r + 6))], fill=color, width=width)
    draw.ellipse([x - 2, y - 2, x + 2, y + 2], fill=color)


def particles(img: Image.Image, seed: int, color, count=60, size=2.2, glow=6):
    rng = random.Random(seed)
    w, h = img.size
    layer = Image.new("RGB", (w, h), (0, 0, 0))
    d = ImageDraw.Draw(layer)
    for _ in range(count):
        x = rng.uniform(0, w)
        y = rng.uniform(0, h)
        r = rng.uniform(0.6, size)
        b = rng.uniform(0.25, 1.0)
        d.ellipse([x - r, y - r, x + r, y + r], fill=tuple(int(c * b) for c in color))
    return add_glow(img, layer, glow, 0.8)


# ---------------------------------------------------------------------------
# Backgrounds
# ---------------------------------------------------------------------------

def make_menu_bg():
    w, h = 720, 1280
    base = linear_gradient(w, h, [
        (0.0, (3, 5, 12)), (0.35, (8, 16, 36)), (0.65, (10, 22, 46)), (1.0, (3, 6, 14)),
    ])
    base = nebula(base, 11, [(20, 90, 190), (60, 40, 150), (10, 120, 130), (120, 60, 30)], 9)
    base = starfield(base, 12, 420)
    # planet limb, lower left
    planet = Image.new("RGB", (w, h), (0, 0, 0))
    pd = ImageDraw.Draw(planet)
    pd.ellipse([-420, 760, 360, 1540], fill=(9, 14, 26))
    pd.arc([-430, 750, 370, 1550], 285, 70, fill=(52, 128, 200), width=5)
    pd.arc([-450, 730, 390, 1570], 300, 55, fill=(18, 60, 110), width=10)
    base = screen(base, planet)
    # distant fleet
    fleet = Image.new("RGB", (w, h), (0, 0, 0))
    fd = ImageDraw.Draw(fleet)
    for (x, y, s, flip) in [(520, 430, 0.55, -1), (585, 540, 0.85, -1), (180, 640, 0.4, 1), (470, 300, 0.3, -1)]:
        ship(fd, x, y, s, (15, 26, 44), (70, 140, 200), (40, 130, 220), flip)
    base = screen(base, fleet.filter(ImageFilter.GaussianBlur(1.2)))
    # energy streaks
    streaks = Image.new("RGB", (w, h), (0, 0, 0))
    sd = ImageDraw.Draw(streaks)
    for (x, y, ln, a) in [(90, 980, 260, 70), (520, 1030, 180, 50), (300, 250, 150, 40)]:
        sd.line([x, y, x + ln, y - 6], fill=(a // 2, a, a + 40), width=1)
    base = add_glow(base, streaks, 8, 0.7)
    base = hex_pattern(base, (40, 120, 180), 14, 44)
    base = particles(base, 13, (60, 180, 240), 90, 1.8, 5)
    base = vignette(base, 0.62)
    return soft_frame(base, (50, 170, 230), 45)


def make_board_bg():
    w, h = 720, 1280
    base = linear_gradient(w, h, [
        (0.0, (10, 8, 18)), (0.28, (20, 12, 26)), (0.5, (5, 11, 24)), (0.72, (8, 18, 36)), (1.0, (3, 7, 16)),
    ])
    base = nebula(base, 21, [(80, 20, 40), (10, 70, 150), (30, 20, 90)], 7)
    base = starfield(base, 22, 220, 0.7)
    # opposing holo grids
    top = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    td = ImageDraw.Draw(top)
    for i in range(9):
        y = 120 + i * 44
        td.line([0, y, w, y], fill=(120, 40, 60, max(8, 40 - i * 3)), width=1)
    for x in range(0, w, 72):
        td.line([x, 120, w // 2 + (x - w // 2) * 0.35, 470], fill=(120, 40, 60, 18), width=1)
    bot = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    bd = ImageDraw.Draw(bot)
    for i in range(9):
        y = h - 120 - i * 44
        bd.line([0, y, w, y], fill=(40, 120, 200, max(8, 40 - i * 3)), width=1)
    for x in range(0, w, 72):
        bd.line([x, h - 120, w // 2 + (x - w // 2) * 0.35, h - 470], fill=(40, 120, 200, 18), width=1)
    base = Image.alpha_composite(base.convert("RGBA"), Image.alpha_composite(top, bot)).convert("RGB")
    # central energy band
    band = Image.new("RGB", (w, h), (0, 0, 0))
    bnd = ImageDraw.Draw(band)
    bnd.rectangle([0, h // 2 - 3, w, h // 2 + 3], fill=(25, 110, 150))
    bnd.rectangle([0, h // 2 - 1, w, h // 2 + 1], fill=(90, 220, 250))
    base = add_glow(base, band, 24, 0.9)
    base = hex_pattern(base, (30, 70, 110), 12, 48)
    base = particles(base, 23, (50, 140, 220), 70, 1.6, 4)
    base = vignette(base, 0.7)
    return soft_frame(base, (40, 130, 190), 35)


def make_commander(faction: str):
    w = h = 320
    f = FACTIONS[faction]
    base = linear_gradient(w, h, [(0, f["dark"]), (1, (2, 4, 8))])
    base = radial_light(w, h, (w * 0.5, h * 0.42), w * 0.55, f["primary"])
    base = screen(base, radial_light(w, h, (w * 0.5, h * 0.45), w * 0.4,
                                    tuple(int(c * 0.35) for c in f["primary"])))
    base = starfield(base, hash(faction) & 0xFFFF, 70, 0.6)
    base = hex_pattern(base, f["primary"], 18, 30)
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    if faction == "UNE":
        soldier(d, w / 2, h * 0.62, 2.4, (12, 22, 38), f["secondary"], (120, 230, 255))
        reticle(d, w / 2, h * 0.44, 126, (*f["primary"], 60), 1)
        d.arc([20, 20, w - 20, h - 20], 200, 340, fill=(*f["secondary"], 90), width=2)
    elif faction == "XENOS":
        creature(d, w / 2, h * 0.6, 2.7, (10, 24, 12), f["primary"], (255, 70, 80))
        for i in range(16):
            a = math.radians(i * 22.5)
            r = 120
            x = w / 2 + math.cos(a) * r
            y = h / 2 + math.sin(a) * r
            d.ellipse([x - 3, y - 3, x + 3, y + 3], fill=(*f["secondary"], 110))
        d.arc([10, 10, w - 10, h - 10], 10, 160, fill=(*f["secondary"], 110), width=2)
    else:
        drone(d, w / 2, h * 0.58, 2.6, (8, 18, 28), f["primary"], (230, 255, 255))
        for r in (70, 104, 140):
            d.arc([w / 2 - r, h / 2 - r, w / 2 + r, h / 2 + r], 0, 360,
                  fill=(*f["secondary"], 70), width=1)
        reticle(d, w / 2, h / 2 - 28, 42, (*f["accent"], 120), 1)
    base = Image.alpha_composite(base.convert("RGBA"), layer).convert("RGB")
    base = scanlines(base, 24, 3)
    base = vignette(base, 0.5)
    return base.resize((256, 256), Image.LANCZOS)


# ---------------------------------------------------------------------------
# Card art
# ---------------------------------------------------------------------------

def _card_scene(faction: str, kind: str, seed: int):
    f = FACTIONS[faction]
    w, h = 1024, 768  # 2x supersampling
    base = linear_gradient(w, h, [
        (0.0, tuple(int(c * 0.55) for c in f["dark"])),
        (0.45, f["dark"]),
        (1.0, (2, 3, 6)),
    ])
    base = nebula(base, seed, [f["primary"], f["secondary"], f["accent"], (40, 60, 110)], 6)
    base = starfield(base, seed + 1, 260, 0.85)
    base = radial_light(w, h, (w * 0.5, h * 0.52), w * 0.55,
                        tuple(int(c * 0.35) for c in f["primary"])) if False else base
    base = screen(base, radial_light(w, h, (w * 0.52, h * 0.55), w * 0.5,
                                     tuple(int(c * 0.28) for c in f["primary"])))
    # ground horizon
    hor = Image.new("RGB", (w, h), (0, 0, 0))
    hd = ImageDraw.Draw(hor)
    hd.polygon([(0, h * 0.78), (w * 0.3, h * 0.7), (w * 0.62, h * 0.76), (w, h * 0.66), (w, h), (0, h)],
               fill=tuple(int(c * 0.45) for c in f["dark"]))
    hd.line([(0, h * 0.78), (w * 0.3, h * 0.7), (w * 0.62, h * 0.76), (w, h * 0.66)],
            fill=f["primary"], width=2)
    base = screen(base, hor)

    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    rng = random.Random(seed)
    cx, cy = w / 2, h * 0.54

    if faction == "UNE":
        if kind == "unit":
            soldier(d, w * 0.38, h * 0.64, 4.4, (10, 20, 36), f["secondary"], (120, 230, 255))
            soldier(d, w * 0.62, h * 0.7, 3.2, (8, 16, 30), f["primary"], (120, 230, 255))
            ship(d, w * 0.72, h * 0.3, 1.5, (12, 24, 42), f["primary"], (50, 140, 240), flip=1)
        else:
            tower(d, w * 0.52, h * 0.55, 3.2, (10, 22, 40), f["secondary"], (120, 235, 255))
            ship(d, w * 0.25, h * 0.36, 1.1, (12, 24, 42), f["primary"], (50, 140, 240), flip=1)
            for i in range(3):
                d.arc([w * 0.52 - 150 - i * 26, h * 0.55 - 150 - i * 26,
                       w * 0.52 + 150 + i * 26, h * 0.55 + 150 + i * 26],
                      200, 340, fill=(*f["primary"], 70), width=2)
            d.line([(w * 0.52, h * 0.55 - 300), (w * 0.52, h * 0.55 - 140)],
                   fill=(180, 240, 255, 160), width=6)
    elif faction == "XENOS":
        if kind == "unit":
            creature(d, w * 0.46, h * 0.58, 4.0, (10, 24, 10), f["primary"], (255, 70, 80))
            creature(d, w * 0.72, h * 0.68, 2.6, (8, 18, 8), f["secondary"], (255, 90, 90))
        else:
            organic_hive(d, w * 0.5, h * 0.58, 3.6, (10, 22, 10), f["primary"], (255, 80, 90))
            for i in range(5):
                d.line([(w * 0.5 + rng.uniform(-200, 200), h * 0.75),
                        (w * 0.5 + rng.uniform(-260, 260), h * 0.95)],
                       fill=(*f["secondary"], 120), width=2)
        # spores
        for _ in range(45):
            x = rng.uniform(0, w)
            y = rng.uniform(0, h)
            r = rng.uniform(1, 5)
            d.ellipse([x - r, y - r, x + r, y + r], fill=(*f["primary"], rng.randint(70, 190)))
    elif faction == "NEXUS":
        if kind == "unit":
            drone(d, w * 0.46, h * 0.53, 4.0, (8, 18, 28), f["primary"], (235, 255, 255))
            drone(d, w * 0.72, h * 0.34, 2.2, (8, 18, 28), f["secondary"], (235, 255, 255))
            drone(d, w * 0.26, h * 0.36, 1.8, (8, 18, 28), f["secondary"], (235, 255, 255))
        else:
            tower(d, w * 0.5, h * 0.6, 3.6, (6, 16, 26), f["primary"], (235, 255, 255))
            for r in (150, 230, 310):
                d.arc([w * 0.5 - r, h * 0.45 - r, w * 0.5 + r, h * 0.45 + r],
                      210, 330, fill=(*f["secondary"], 80), width=2)
            # circuit geometry
            for i in range(6):
                y = h * 0.25 + i * 60
                d.line([(w * 0.06, y), (w * 0.28, y), (w * 0.36, y + 20), (w * 0.5, y + 20)],
                       fill=(*f["primary"], 90), width=2)
    else:  # NEUTRAL
        if kind == "unit":
            ship(d, w * 0.5, h * 0.58, 3.0, (20, 22, 28), (200, 210, 230), (255, 200, 100), flip=1)
            ship(d, w * 0.7, h * 0.36, 1.3, (20, 22, 28), (150, 165, 190), (255, 200, 100), flip=-1)
        else:
            tower(d, w * 0.5, h * 0.56, 3.0, (16, 18, 24), (200, 210, 230), (255, 210, 120))
            # cargo crates
            for i in range(3):
                x = w * 0.24 + i * 90
                d.rectangle([x, h * 0.7, x + 60, h * 0.82], fill=(30, 34, 44), outline=(140, 150, 170), width=2)
                d.line([x, h * 0.76, x + 60, h * 0.76], fill=(255, 200, 100), width=2)

    base = Image.alpha_composite(base.convert("RGBA"), layer).convert("RGB")
    # atmospheric haze
    haze = Image.new("RGB", (w, h), (0, 0, 0))
    hd = ImageDraw.Draw(haze)
    for i in range(12):
        y = h * 0.55 + i * 18
        hd.line([0, y, w, y], fill=tuple(int(c * 0.04) for c in f["primary"]), width=2)
    base = screen(base, haze.filter(ImageFilter.GaussianBlur(10)))
    base = particles(base, seed + 2, f["primary"], 50, 3.0, 8)
    base = vignette(base, 0.62)
    return base.resize((512, 384), Image.LANCZOS)


def _card_art_variant(archetype: Image.Image, seed: int, faction: str, kind: str) -> Image.Image:
    rng = random.Random(seed)
    w, h = archetype.size
    img = archetype.copy()
    if rng.random() < 0.5:
        img = img.transpose(Image.FLIP_LEFT_RIGHT)
    # deterministic crop/zoom
    zoom = rng.uniform(1.0, 1.16)
    cw, ch = int(w / zoom), int(h / zoom)
    x = rng.randint(0, w - cw)
    y = rng.randint(0, h - ch)
    img = img.crop((x, y, x + cw, y + ch)).resize((w, h), Image.LANCZOS)
    # subtle hue/value shift
    hsv = np.asarray(img.convert("HSV")).astype(np.int16)
    shift = int(rng.uniform(-7, 7))
    hsv[..., 0] = (hsv[..., 0] + shift) % 256
    hsv[..., 2] = np.clip(hsv[..., 2].astype(np.float32) * rng.uniform(0.92, 1.08), 0, 255).astype(np.int16)
    img = Image.fromarray(np.clip(hsv, 0, 255).astype(np.uint8), "HSV").convert("RGB")
    # unique holographic motif
    motif = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(motif)
    f = FACTIONS[faction]
    style = rng.choice(("hex", "rings", "circuit", "target"))
    col = (*f["primary"], rng.randint(30, 62))
    if style == "hex":
        cx, cy = rng.uniform(0.2, 0.8) * w, rng.uniform(0.25, 0.75) * h
        r = rng.uniform(70, 130)
        for k in range(rng.randint(2, 4)):
            rr = r + k * 26
            pts = [(cx + math.cos(math.radians(60 * i)) * rr, cy + math.sin(math.radians(60 * i)) * rr) for i in range(6)]
            d.polygon(pts, outline=col)
    elif style == "rings":
        cx, cy = w / 2, h / 2
        for k in range(rng.randint(3, 6)):
            rr = rng.uniform(60, 210)
            d.arc([cx - rr, cy - rr, cx + rr, cy + rr], rng.randint(0, 360), rng.randint(400, 720), fill=col, width=2)
    elif style == "circuit":
        y = rng.uniform(0.2, 0.8) * h
        d.line([(0, y), (w * 0.3, y), (w * 0.4, y + 26), (w, y + 26)], fill=col, width=2)
        for k in range(4):
            x = rng.uniform(0.1, 0.9) * w
            d.line([(x, y), (x, y + rng.choice([-40, 40]))], fill=col, width=2)
    else:
        cx, cy = rng.uniform(0.3, 0.7) * w, rng.uniform(0.35, 0.65) * h
        reticle(d, cx, cy, rng.uniform(50, 90), col, 2)
    img = Image.alpha_composite(img.convert("RGBA"), motif).convert("RGB")
    img = scanlines(img, 14, 3)
    return vignette(img, 0.56)


def make_card_arts(cards):
    # 8 archetypes
    archetypes = {}
    for faction in ("UNE", "XENOS", "NEXUS", "NEUTRAL"):
        for kind in ("unit", "technology"):
            seed = 1000 + sum(ord(c) for c in faction) * 7 + (0 if kind == "unit" else 31)
            art = _card_scene(faction, kind, seed)
            archetypes[(faction, kind)] = art
            art.save(os.path.join(ASSETS, "cards", f"art_{faction.lower()}_{kind}.png"), optimize=True)
    # per-card variants
    for card in cards:
        faction = str(card.get("faction", "NEUTRAL"))
        kind = "unit" if str(card.get("type", "unit")) == "unit" else "technology"
        seed = sum((i + 1) * ord(c) for i, c in enumerate(str(card.get("id", "x")))) + 77
        art = _card_art_variant(archetypes[(faction, kind)], seed, faction, kind)
        art.save(os.path.join(ASSETS, "cards", f"art_{card['id']}.png"), optimize=True)


# ---------------------------------------------------------------------------
# UI art
# ---------------------------------------------------------------------------

def make_logo():
    w, h = 720, 240
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # emblem: hexagon + orbit
    cx, cy = 105, 118
    hexpts = [(cx + math.cos(math.radians(60 * i)) * 62, cy + math.sin(math.radians(60 * i)) * 62) for i in range(6)]
    d.polygon(hexpts, outline=(60, 200, 240, 230), width=4)
    d.polygon([(cx + math.cos(math.radians(60 * i)) * 42, cy + math.sin(math.radians(60 * i)) * 42) for i in range(6)],
              outline=(150, 235, 255, 170), width=2)
    d.ellipse([cx - 14, cy - 14, cx + 14, cy + 14], fill=(120, 230, 255, 235))
    d.ellipse([cx - 30, cy - 30, cx + 30, cy + 30], outline=(60, 160, 220, 170), width=1)
    for a in (25, 205):
        rad = math.radians(a)
        d.ellipse([cx + math.cos(rad) * 58 - 3, cy + math.sin(rad) * 58 - 3,
                   cx + math.cos(rad) * 58 + 3, cy + math.sin(rad) * 58 + 3], fill=(255, 220, 130, 230))
    # glow behind emblem
    glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse([cx - 80, cy - 80, cx + 80, cy + 80], fill=(30, 130, 200, 80))
    glow = glow.filter(ImageFilter.GaussianBlur(24))
    img = Image.alpha_composite(glow, img)
    d = ImageDraw.Draw(img)

    fb = ImageFont.truetype(FONT_BOLD, 96)
    fs = ImageFont.truetype(FONT_SEMI, 30)
    # subtitle tracking
    d.text((225, 22), "P R O J E C T", font=fs, fill=(120, 205, 240, 225))
    img = gradient_text(img, (196, 52), "NEXUS", fb, (245, 252, 255), (70, 190, 235), spacing=6)
    d = ImageDraw.Draw(img)
    d.line([(210, 176), (690, 176)], fill=(60, 170, 220, 150), width=2)
    d.line([(210, 184), (520, 184)], fill=(255, 205, 110, 120), width=1)
    d.text((214, 194), "TACTICAL CARD PROTOCOL", font=ImageFont.truetype(FONT_SEMI, 22), fill=(150, 175, 200, 220))
    return img


def make_icons():
    specs = {
        "icon_energy": (70, 190, 255),
        "icon_attack": (255, 110, 100),
        "icon_health": (255, 95, 115),
        "icon_shield": (90, 205, 255),
        "icon_credit": (255, 205, 100),
        "icon_pack": (100, 210, 250),
        "icon_deck": (140, 190, 240),
        "icon_trophy": (255, 210, 110),
        "icon_card": (190, 220, 250),
        "icon_spark": (255, 225, 140),
        "icon_skull": (255, 90, 100),
        "icon_arrow": (200, 225, 250),
    }
    S = 4
    size = 64
    for name, col in specs.items():
        im = Image.new("RGBA", (size * S, size * S), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        c = (*col, 255)
        dim = (*[int(v * 0.5) for v in col], 210)
        m = size * S / 64
        if name == "icon_energy":
            d.polygon([(36 * m, 6 * m), (16 * m, 36 * m), (30 * m, 36 * m), (26 * m, 58 * m),
                       (48 * m, 26 * m), (33 * m, 26 * m)], fill=c)
            d.polygon([(36 * m, 6 * m), (16 * m, 36 * m), (30 * m, 36 * m), (26 * m, 58 * m),
                       (48 * m, 26 * m), (33 * m, 26 * m)], outline=(255, 255, 255, 120), width=int(1.5 * m))
        elif name == "icon_attack":
            d.line([(14 * m, 50 * m), (48 * m, 14 * m)], fill=c, width=int(5 * m))
            d.polygon([(48 * m, 14 * m), (52 * m, 22 * m), (42 * m, 21 * m)], fill=c)
            d.line([(16 * m, 44 * m), (22 * m, 50 * m)], fill=(255, 255, 255, 180), width=int(2 * m))
            d.line([(20 * m, 14 * m), (50 * m, 46 * m)], fill=dim, width=int(4 * m))
            d.polygon([(20 * m, 14 * m), (26 * m, 12 * m), (22 * m, 20 * m)], fill=dim)
        elif name == "icon_health":
            d.polygon([(32 * m, 54 * m), (10 * m, 32 * m), (10 * m, 20 * m), (20 * m, 12 * m),
                       (32 * m, 22 * m), (44 * m, 12 * m), (54 * m, 20 * m), (54 * m, 32 * m)], fill=c)
            d.line([(24 * m, 28 * m), (40 * m, 28 * m)], fill=(255, 255, 255, 170), width=int(2 * m))
            d.line([(32 * m, 20 * m), (32 * m, 36 * m)], fill=(255, 255, 255, 170), width=int(2 * m))
        elif name == "icon_shield":
            d.polygon([(32 * m, 8 * m), (54 * m, 16 * m), (50 * m, 40 * m), (32 * m, 56 * m),
                       (14 * m, 40 * m), (10 * m, 16 * m)], outline=c, width=int(4 * m))
            d.line([(32 * m, 14 * m), (32 * m, 50 * m)], fill=dim, width=int(1.5 * m))
        elif name == "icon_credit":
            hexpts = [(32 * m + math.cos(math.radians(60 * i)) * 24 * m,
                       32 * m + math.sin(math.radians(60 * i)) * 24 * m) for i in range(6)]
            d.polygon(hexpts, outline=c, width=int(3 * m))
            d.text((22 * m, 18 * m), "N", font=ImageFont.truetype(FONT_BOLD, int(30 * m)), fill=c)
        elif name == "icon_pack":
            d.rounded_rectangle([16 * m, 10 * m, 48 * m, 54 * m], radius=int(6 * m), outline=c, width=int(3 * m))
            d.line([(16 * m, 22 * m), (48 * m, 22 * m)], fill=dim, width=int(2 * m))
            d.polygon([(32 * m, 30 * m), (40 * m, 38 * m), (32 * m, 46 * m), (24 * m, 38 * m)],
                      outline=(255, 255, 255, 200), width=int(2 * m))
        elif name == "icon_deck":
            for i in range(3):
                o = i * 5 * m
                d.rounded_rectangle([14 * m + o, 12 * m + o, 42 * m + o, 50 * m + o], radius=int(4 * m),
                                    outline=c, width=int(2 * m))
        elif name == "icon_trophy":
            d.arc([20 * m, 12 * m, 44 * m, 34 * m], 180, 360, fill=c, width=int(3 * m))
            d.line([(20 * m, 22 * m), (14 * m, 26 * m), (18 * m, 34 * m), (24 * m, 32 * m)], fill=c, width=int(2 * m))
            d.line([(44 * m, 22 * m), (50 * m, 26 * m), (46 * m, 34 * m), (40 * m, 32 * m)], fill=c, width=int(2 * m))
            d.line([(32 * m, 34 * m), (32 * m, 46 * m)], fill=c, width=int(3 * m))
            d.line([(24 * m, 50 * m), (40 * m, 50 * m)], fill=c, width=int(3 * m))
        elif name == "icon_card":
            d.rounded_rectangle([18 * m, 10 * m, 46 * m, 54 * m], radius=int(4 * m), outline=c, width=int(3 * m))
            d.rectangle([22 * m, 16 * m, 42 * m, 30 * m], outline=dim, width=int(1.5 * m))
            d.line([(22 * m, 38 * m), (42 * m, 38 * m)], fill=dim, width=int(1.5 * m))
            d.line([(22 * m, 44 * m), (36 * m, 44 * m)], fill=dim, width=int(1.5 * m))
        elif name == "icon_spark":
            for a in range(0, 360, 45):
                r0, r1 = (10 if a % 90 else 16) * m, 28 * m
                rad = math.radians(a)
                d.line([(32 * m + math.cos(rad) * r0, 32 * m + math.sin(rad) * r0),
                        (32 * m + math.cos(rad) * r1, 32 * m + math.sin(rad) * r1)], fill=c, width=int(2 * m))
            d.ellipse([27 * m, 27 * m, 37 * m, 37 * m], fill=(255, 255, 255, 220))
        elif name == "icon_skull":
            d.ellipse([16 * m, 12 * m, 48 * m, 42 * m], fill=c)
            d.rectangle([24 * m, 38 * m, 40 * m, 52 * m], fill=c)
            d.ellipse([23 * m, 23 * m, 30 * m, 31 * m], fill=(20, 10, 14, 255))
            d.ellipse([34 * m, 23 * m, 41 * m, 31 * m], fill=(20, 10, 14, 255))
            d.polygon([(32 * m, 31 * m), (29 * m, 36 * m), (35 * m, 36 * m)], fill=(20, 10, 14, 255))
        elif name == "icon_arrow":
            d.line([(14 * m, 32 * m), (50 * m, 32 * m)], fill=c, width=int(4 * m))
            d.line([(36 * m, 18 * m), (50 * m, 32 * m), (36 * m, 46 * m)], fill=c, width=int(4 * m))
        im = im.resize((size, size), Image.LANCZOS)
        im.save(os.path.join(ASSETS, "ui", name + ".png"), optimize=True)


def make_rarity_gems():
    colors = {
        "common": (170, 180, 195),
        "rare": (70, 130, 255),
        "epic": (170, 90, 255),
        "legendary": (255, 195, 70),
    }
    S = 4
    size = 48
    for rarity, col in colors.items():
        im = Image.new("RGBA", (size * S, size * S), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        m = size * S / 48
        pts = [(24 * m, 4 * m), (43 * m, 15 * m), (43 * m, 33 * m), (24 * m, 44 * m),
               (5 * m, 33 * m), (5 * m, 15 * m)]
        d.polygon(pts, fill=(*col, 60))
        d.polygon(pts, outline=(*col, 255), width=int(2.5 * m))
        d.polygon([(24 * m, 11 * m), (35 * m, 18 * m), (24 * m, 37 * m), (13 * m, 18 * m)],
                  fill=(*[min(255, int(v * 1.25 + 30)) for v in col], 190))
        d.line([(24 * m, 11 * m), (24 * m, 37 * m)], fill=(255, 255, 255, 120), width=int(1.2 * m))
        if rarity == "legendary":
            d.line([(24 * m, 14 * m), (24 * m, 34 * m)], fill=(255, 255, 255, 220), width=int(1.4 * m))
            d.line([(16 * m, 23 * m), (32 * m, 23 * m)], fill=(255, 255, 255, 220), width=int(1.4 * m))
        im = im.resize((size, size), Image.LANCZOS)
        im.save(os.path.join(ASSETS, "ui", "rarity_%s.png" % rarity), optimize=True)


def make_pack_art():
    w, h = 560, 800
    f = FACTIONS["NEXUS"]
    base = linear_gradient(w, h, [(0, (4, 8, 16)), (0.5, (8, 20, 38)), (1, (3, 6, 12))])
    base = nebula(base, 71, [(20, 110, 180), (80, 50, 160), (10, 90, 120)], 6)
    base = starfield(base, 72, 180, 0.8)
    # pack body
    body = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(body)
    x0, y0, x1, y1 = 70, 60, w - 70, h - 60
    d.rounded_rectangle([x0, y0, x1, y1], radius=26, fill=(10, 20, 36, 245), outline=(60, 210, 240, 220), width=3)
    d.rounded_rectangle([x0 + 10, y0 + 10, x1 - 10, y1 - 10], radius=20, outline=(25, 70, 100, 200), width=1)
    # holo sheen
    for i in range(18):
        xx = x0 + 12 + i * 12
        d.line([(xx, y1 - 30), (xx + 120, y0 + 30)], fill=(80, 220, 250, 10), width=8)
    # top seal
    d.rectangle([x0, y0, x1, y0 + 48], fill=(16, 40, 66, 240))
    d.line([(x0, y0 + 48), (x1, y0 + 48)], fill=(80, 220, 250, 180), width=2)
    for i in range(9):
        d.line([(x0 + 18 + i * 56, y0 + 16), (x0 + 30 + i * 56, y0 + 16)],
               fill=(120, 220, 250, 120), width=3)
    # central emblem
    cx, cy = w // 2, int(h * 0.46)
    for r, a, wd in ((112, 90, 3), (86, 140, 2), (58, 200, 2)):
        d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(70, 215, 245, a), width=wd)
    hexp = [(cx + math.cos(math.radians(60 * i)) * 92, cy + math.sin(math.radians(60 * i)) * 92) for i in range(6)]
    d.polygon(hexp, outline=(110, 235, 255, 220), width=3)
    d.polygon([(cx + math.cos(math.radians(60 * i)) * 48, cy + math.sin(math.radians(60 * i)) * 48) for i in range(6)],
              fill=(20, 90, 130, 200), outline=(200, 250, 255, 230), width=2)
    reticle(d, cx, cy, 32, (235, 255, 255, 220), 2)
    # bottom bar
    d.rectangle([x0 + 22, y1 - 92, x1 - 22, y1 - 26], fill=(8, 16, 28, 220), outline=(50, 150, 190, 160), width=1)
    for i in range(5):
        d.ellipse([x0 + 40 + i * 88, y1 - 66, x0 + 58 + i * 88, y1 - 48],
                  outline=(255, 205, 110, 170), width=2)
    base = Image.alpha_composite(base.convert("RGBA"), body).convert("RGB")
    base = add_glow(base, radial_light(w, h, (cx, cy), 240, (20, 100, 140)), 30, 0.8)
    base = particles(base, 73, (70, 210, 250), 45, 2.4, 6)
    base = scanlines(base, 16, 3)
    return vignette(base, 0.4).resize((420, 600), Image.LANCZOS)


def make_banner(victory: bool):
    w, h = 720, 320
    if victory:
        colors = [(40, 130, 200), (255, 205, 100), (70, 230, 200)]
        base = linear_gradient(w, h, [(0, (3, 12, 22)), (0.5, (8, 34, 44)), (1, (3, 10, 18))])
    else:
        colors = [(180, 30, 50), (255, 70, 70), (120, 20, 60)]
        base = linear_gradient(w, h, [(0, (16, 4, 8)), (0.5, (38, 8, 16)), (1, (10, 2, 6))])
    base = nebula(base, 81 if victory else 82, colors, 6)
    base = starfield(base, 83, 130, 0.7)
    rays = Image.new("RGB", (w, h), (0, 0, 0))
    d = ImageDraw.Draw(rays)
    for i in range(18):
        a = math.radians(i * 20)
        d.line([(w / 2, h / 2), (w / 2 + math.cos(a) * 460, h / 2 + math.sin(a) * 460)],
               fill=tuple(int(c * 0.14) for c in colors[0]), width=2)
    base = add_glow(base, rays, 14, 0.7)
    base = hex_pattern(base, colors[1], 12, 36)
    base = particles(base, 84, colors[1], 55, 2.2, 6)
    # center glow
    base = screen(base, radial_light(w, h, (w / 2, h / 2), w * 0.45,
                                     tuple(int(c * 0.35) for c in colors[1])))
    return vignette(base, 0.5)


# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

def main() -> None:
    ensure_dirs()
    with open(CARDS_JSON, encoding="utf-8") as fh:
        cards = json.load(fh)
    print("menu background...")
    make_menu_bg().save(os.path.join(ASSETS, "backgrounds", "menu_bg.png"), optimize=True)
    print("battlefield background...")
    make_board_bg().save(os.path.join(ASSETS, "backgrounds", "board_bg.png"), optimize=True)
    print("commanders...")
    for faction in ("UNE", "XENOS", "NEXUS"):
        make_commander(faction).save(os.path.join(ASSETS, "ui", "commander_%s.png" % faction.lower()), optimize=True)
    print("logo...")
    make_logo().save(os.path.join(ASSETS, "ui", "logo.png"), optimize=True)
    print("icons...")
    make_icons()
    make_rarity_gems()
    print("pack art...")
    make_pack_art().save(os.path.join(ASSETS, "ui", "pack_basic.png"), optimize=True)
    print("banners...")
    make_banner(True).save(os.path.join(ASSETS, "ui", "banner_victory.png"), optimize=True)
    make_banner(False).save(os.path.join(ASSETS, "ui", "banner_defeat.png"), optimize=True)
    print("card art (%d cards)..." % len(cards))
    make_card_arts(cards)
    print("done")


if __name__ == "__main__":
    main()
