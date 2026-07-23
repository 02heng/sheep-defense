#!/usr/bin/env python3
"""Generate cohesive top-down pastoral sprites for Sheep Defense (no API)."""

from __future__ import annotations

import math
import random
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "sprites"


def save(name: str, img: Image.Image, subdir: str = "") -> None:
    base = OUT / subdir if subdir else OUT
    base.mkdir(parents=True, exist_ok=True)
    path = base / name
    img.save(path, "PNG")
    print(f"wrote {subdir + '/' if subdir else ''}{name} ({img.width}x{img.height})")


def _shade(base: tuple[int, int, int], delta: int) -> tuple[int, int, int]:
    return tuple(max(0, min(255, c + delta)) for c in base)


def make_grass_bg(w: int = 1280, h: int = 720) -> Image.Image:
    rng = np.random.default_rng(7)
    y = np.linspace(0, 1, h, dtype=np.float32)[:, None]
    x = np.linspace(0, 1, w, dtype=np.float32)[None, :]
    base = np.zeros((h, w, 3), dtype=np.float32)
    base[:, :, 0] = 0.20 + 0.07 * y + 0.02 * np.sin(x * 22)
    base[:, :, 1] = 0.50 + 0.10 * y + 0.03 * np.cos(y * 14)
    base[:, :, 2] = 0.16 + 0.04 * (1 - y)
    rgb = np.clip((base + rng.random((h, w, 3)) * 0.05) * 255, 0, 255).astype(np.uint8)
    img = Image.fromarray(rgb, "RGB").convert("RGBA")
    draw = ImageDraw.Draw(img)
    for _ in range(1100):
        px = rng.integers(0, w)
        py = rng.integers(int(h * 0.12), h)
        g = rng.integers(80, 135)
        draw.ellipse((px - 2, py - 3, px + 2, py + 1), fill=(g - 25, g + 35, g - 35))
    for _ in range(180):
        px = rng.integers(0, w)
        py = rng.integers(int(h * 0.15), h)
        draw.point((px, py), fill=(235, 235, 200, 180))
    return img


def make_wolf(size: int, body: tuple, accent: tuple, eye: tuple = (25, 25, 30)) -> Image.Image:
    return make_wolf_frame(size, body, accent, eye, frame=0, total_frames=1)


def make_wolf_frame(
    size: int,
    body: tuple,
    accent: tuple,
    eye: tuple,
    frame: int,
    total_frames: int,
    carrying: bool = False,
) -> Image.Image:
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx, cy = size // 2, size // 2 + size // 12
    phase = (frame / max(total_frames, 1)) * math.pi * 2.0
    bob = int(math.sin(phase) * size * 0.03)
    cy += bob
    leg_swing = math.sin(phase) * size * 0.08
    body_shift = math.cos(phase) * size * 0.04

    d.ellipse(
        (cx - size * 0.30 + body_shift, cy - size * 0.20, cx + size * 0.30 + body_shift, cy + size * 0.24),
        fill=body,
    )
    head_x = cx + size * 0.06 + body_shift * 0.5
    d.ellipse((head_x, cy - size * 0.30, head_x + size * 0.30, cy - size * 0.02), fill=body)
    d.ellipse((head_x + size * 0.14, cy - size * 0.14, head_x + size * 0.34, cy + size * 0.04), fill=accent)
    d.polygon([
        (head_x + size * 0.10, cy - size * 0.30),
        (head_x + size * 0.16, cy - size * 0.46),
        (head_x + size * 0.24, cy - size * 0.28),
    ], fill=body)
    d.ellipse((head_x + size * 0.20, cy - size * 0.18, head_x + size * 0.25, cy - size * 0.13), fill=eye)
    d.ellipse((cx - size * 0.40 + body_shift, cy - size * 0.06, cx - size * 0.16 + body_shift, cy + size * 0.14), fill=body)

    paw_back = (cx - size * 0.22 + body_shift - leg_swing, cy + size * 0.16, cx - size * 0.10 + body_shift - leg_swing, cy + size * 0.26)
    paw_front = (cx + size * 0.02 + body_shift + leg_swing, cy + size * 0.16, cx + size * 0.14 + body_shift + leg_swing, cy + size * 0.26)
    d.ellipse(paw_back, fill=accent)
    d.ellipse(paw_front, fill=accent)

    if carrying:
        d.ellipse((cx - size * 0.08, cy - size * 0.34, cx + size * 0.18, cy - size * 0.10), fill=(245, 245, 250, 230))
        d.ellipse((cx + size * 0.02, cy - size * 0.30, cx + size * 0.14, cy - size * 0.18), fill=(35, 35, 40, 255))

    return img.filter(ImageFilter.GaussianBlur(0.35))


def compose_horizontal_sheet(frames: list[Image.Image]) -> Image.Image:
    if not frames:
        raise ValueError("frames must not be empty")
    fw, fh = frames[0].size
    sheet = Image.new("RGBA", (fw * len(frames), fh), (0, 0, 0, 0))
    for i, frame in enumerate(frames):
        sheet.paste(frame, (i * fw, 0))
    return sheet


WOLF_PALETTES = {
    "scout": ((115, 115, 125, 255), (95, 95, 105, 255), (25, 25, 30)),
    "warrior": ((135, 88, 58, 255), (105, 68, 42, 255), (25, 25, 30)),
    "tank": ((75, 70, 82, 255), (58, 54, 64, 255), (25, 25, 30)),
    "boss": ((160, 45, 45, 255), (120, 32, 32, 255), (255, 60, 60)),
}

WOLF_FRAME_SIZES = {
    "scout": 56,
    "warrior": 64,
    "tank": 72,
    "boss": 80,
}


def make_wolf_animation_sheets(wolf_key: str) -> tuple[Image.Image, Image.Image]:
    body, accent, eye = WOLF_PALETTES[wolf_key]
    size = WOLF_FRAME_SIZES[wolf_key]
    walk_frames = [
        make_wolf_frame(size, body, accent, eye, i, 4, carrying=False) for i in range(4)
    ]
    carry_frames = [
        make_wolf_frame(size, body, accent, eye, i, 2, carrying=True) for i in range(2)
    ]
    return compose_horizontal_sheet(walk_frames), compose_horizontal_sheet(carry_frames)



def make_sheep(size: int = 64) -> Image.Image:
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx, cy = size // 2, size // 2 + 2
    white = (245, 245, 250, 255)
    shadow = (220, 220, 228, 255)
    d.ellipse((cx - 22, cy - 18, cx + 22, cy + 20), fill=shadow)
    d.ellipse((cx - 20, cy - 20, cx + 20, cy + 18), fill=white)
    for ox, oy in [(-14, -8), (0, -12), (14, -8), (-10, 4), (10, 4)]:
        d.ellipse((cx + ox - 7, cy + oy - 7, cx + ox + 7, cy + oy + 7), fill=white)
    d.ellipse((cx + 8, cy - 6, cx + 20, cy + 6), fill=(35, 35, 40, 255))
    d.ellipse((cx + 14, cy - 2, cx + 18, cy + 2), fill=(255, 180, 180, 255))
    d.ellipse((cx - 8, cy + 14, cx - 4, cy + 20), fill=(40, 40, 45, 255))
    d.ellipse((cx + 4, cy + 14, cx + 8, cy + 20), fill=(40, 40, 45, 255))
    return img


def make_tower_arrow(size: int = 80) -> Image.Image:
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx, cy = size // 2, size // 2 + 4
    wood = (139, 94, 60, 255)
    wood_d = _shade(wood[:3], -25) + (255,)
    roof = (72, 140, 72, 255)
    roof_d = _shade(roof[:3], -30) + (255,)
    d.ellipse((cx - 28, cy + 8, cx + 28, cy + 26), fill=(0, 0, 0, 40))
    d.rectangle((cx - 24, cy - 8, cx + 24, cy + 18), fill=wood_d)
    d.rectangle((cx - 22, cy - 10, cx + 22, cy + 16), fill=wood)
    d.polygon([(cx - 26, cy - 10), (cx, cy - 34), (cx + 26, cy - 10)], fill=roof_d)
    d.polygon([(cx - 22, cy - 10), (cx, cy - 30), (cx + 22, cy - 10)], fill=roof)
    d.rectangle((cx - 4, cy - 22, cx + 4, cy - 8), fill=(90, 60, 35, 255))
    return img


def make_tower_cannon(size: int = 80) -> Image.Image:
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx, cy = size // 2, size // 2 + 6
    stone = (120, 118, 125, 255)
    stone_d = _shade(stone[:3], -35) + (255,)
    d.ellipse((cx - 30, cy + 6, cx + 30, cy + 24), fill=(0, 0, 0, 45))
    d.ellipse((cx - 28, cy - 16, cx + 28, cy + 20), fill=stone_d)
    d.ellipse((cx - 24, cy - 18, cx + 24, cy + 16), fill=stone)
    d.rounded_rectangle((cx - 8, cy - 32, cx + 8, cy - 6), radius=4, fill=(70, 55, 45, 255))
    d.ellipse((cx - 10, cy - 34, cx + 10, cy - 14), fill=(95, 75, 55, 255))
    d.ellipse((cx - 6, cy - 30, cx + 6, cy - 18), fill=(60, 45, 35, 255))
    return img


def make_tower_shock(size: int = 80) -> Image.Image:
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx, cy = size // 2, size // 2 + 8
    stone = (105, 102, 115, 255)
    d.ellipse((cx - 26, cy + 4, cx + 26, cy + 22), fill=(0, 0, 0, 45))
    d.ellipse((cx - 24, cy - 6, cx + 24, cy + 18), fill=_shade(stone[:3], -30) + (255,))
    d.ellipse((cx - 20, cy - 8, cx + 20, cy + 14), fill=stone)
    for r, a in [(22, 50), (16, 80), (10, 120)]:
        d.ellipse((cx - r, cy - r - 6, cx + r, cy + r - 6), outline=(80, 170, 255, a), width=2)
    d.ellipse((cx - 12, cy - 18, cx + 12, cy + 6), fill=(120, 210, 255, 220))
    d.ellipse((cx - 7, cy - 14, cx + 7, cy + 2), fill=(200, 240, 255, 255))
    return img


def make_cave(w: int = 160, h: int = 120) -> Image.Image:
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx, cy = w // 2, h // 2 + 8
    rock = (95, 88, 78, 255)
    moss = (70, 110, 65, 255)
    d.ellipse((cx - 70, cy - 40, cx + 70, cy + 50), fill=rock)
    d.ellipse((cx - 62, cy - 34, cx + 62, cy + 42), fill=_shade(rock[:3], 15) + (255,))
    d.ellipse((cx - 38, cy - 10, cx + 38, cy + 36), fill=(18, 16, 22, 255))
    d.ellipse((cx - 30, cy - 4, cx + 30, cy + 28), fill=(8, 6, 12, 255))
    for ox, oy in [(-55, -20), (50, -15), (-40, 30), (45, 25)]:
        d.ellipse((cx + ox - 10, cy + oy - 8, cx + ox + 10, cy + oy + 8), fill=moss)
    return img


def make_fence(size: int = 48) -> Image.Image:
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    wood = (150, 100, 55, 255)
    wood_d = _shade(wood[:3], -30) + (255,)
    cx = size // 2
    d.rounded_rectangle((cx - 6, 8, cx + 6, size - 8), radius=3, fill=wood_d)
    d.rounded_rectangle((cx - 5, 10, cx + 5, size - 10), radius=2, fill=wood)
    d.rectangle((cx - 18, 18, cx + 18, 22), fill=wood_d)
    d.rectangle((cx - 17, 19, cx + 17, 21), fill=wood)
    d.rectangle((cx - 18, size - 22, cx + 18, size - 18), fill=wood_d)
    return img


def make_arrow(w: int = 32, h: int = 16) -> Image.Image:
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.polygon([(2, h // 2), (10, 2), (10, h - 2)], fill=(180, 180, 190, 255))
    d.rectangle((8, h // 2 - 1, w - 8, h // 2 + 1), fill=(120, 80, 45, 255))
    d.polygon([(w - 2, h // 2), (w - 10, 2), (w - 10, h - 2)], fill=(160, 160, 170, 255))
    return img


def make_cannonball(size: int = 24) -> Image.Image:
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx = size // 2
    d.ellipse((4, 4, size - 4, size - 4), fill=(55, 55, 60, 255))
    d.ellipse((6, 5, size - 8, size - 10), fill=(90, 90, 98, 255))
    d.ellipse((8, 7, size - 12, size - 14), fill=(120, 120, 130, 255))
    return img


def main() -> None:
    save("grass_bg.png", make_grass_bg())
    save("sheep.png", make_sheep(64))
    for key in WOLF_PALETTES:
        body, accent, eye = WOLF_PALETTES[key]
        size = WOLF_FRAME_SIZES[key]
        save(f"wolf_{key}.png", make_wolf(size, body, accent, eye))
        walk_sheet, carry_sheet = make_wolf_animation_sheets(key)
        save(f"wolf_{key}_walk.png", walk_sheet, "wolves")
        save(f"wolf_{key}_carry.png", carry_sheet, "wolves")
    save("tower_arrow.png", make_tower_arrow())
    save("tower_cannon.png", make_tower_cannon())
    save("tower_shock.png", make_tower_shock())
    save("cave.png", make_cave())
    save("fence.png", make_fence())
    save("arrow.png", make_arrow())
    save("cannonball.png", make_cannonball())
    print("All procedural sprites regenerated.")


if __name__ == "__main__":
    main()
