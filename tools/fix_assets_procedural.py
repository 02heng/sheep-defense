#!/usr/bin/env python3
"""Rebuild broken AI sprites: tileable grass + clean top-down wolves."""

from __future__ import annotations

import random
import struct
import zlib
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "sprites"


def save_png(path: Path, arr: np.ndarray) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(arr).save(path, "PNG")


def make_grass_bg(w: int = 1280, h: int = 720) -> np.ndarray:
    rng = np.random.default_rng(42)
    y = np.linspace(0, 1, h, dtype=np.float32)[:, None]
    x = np.linspace(0, 1, w, dtype=np.float32)[None, :]
    base = np.zeros((h, w, 3), dtype=np.float32)
    base[:, :, 0] = 0.22 + 0.08 * y + 0.03 * np.sin(x * 18)
    base[:, :, 1] = 0.48 + 0.12 * y + 0.04 * np.cos(y * 12)
    base[:, :, 2] = 0.18 + 0.05 * (1 - y)
    noise = rng.random((h, w, 3), dtype=np.float32) * 0.06
    rgb = np.clip((base + noise) * 255, 0, 255).astype(np.uint8)
    img = Image.fromarray(rgb, "RGB")
    draw = ImageDraw.Draw(img)
    for _ in range(900):
        px = rng.integers(0, w)
        py = rng.integers(int(h * 0.15), h)
        shade = rng.integers(70, 130)
        draw.ellipse((px - 2, py - 3, px + 2, py + 1), fill=(shade - 20, shade + 40, shade - 30))
    for _ in range(120):
        px = rng.integers(0, w)
        py = rng.integers(int(h * 0.2), h)
        draw.ellipse((px - 1, py - 1, px + 1, py + 1), fill=(240, 240, 210))
    return np.array(img.convert("RGBA"))


def make_wolf(size: int, body: tuple, accent: tuple, scale: float = 1.0) -> Image.Image:
    s = int(size * scale)
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx, cy = s // 2, s // 2 + s // 10
    # body
    d.ellipse((cx - s * 0.28, cy - s * 0.18, cx + s * 0.28, cy + s * 0.22), fill=body)
    # head
    d.ellipse((cx + s * 0.08, cy - s * 0.28, cx + s * 0.34, cy - s * 0.02), fill=body)
    # snout
    d.ellipse((cx + s * 0.22, cy - s * 0.12, cx + s * 0.38, cy + s * 0.02), fill=accent)
    # ear
    d.polygon([
        (cx + s * 0.12, cy - s * 0.28),
        (cx + s * 0.18, cy - s * 0.42),
        (cx + s * 0.24, cy - s * 0.26),
    ], fill=body)
    d.ellipse((cx + s * 0.26, cy - s * 0.16, cx + s * 0.30, cy - s * 0.12), fill=(20, 20, 20, 255))
    # tail
    d.ellipse((cx - s * 0.38, cy - s * 0.05, cx - s * 0.18, cy + s * 0.12), fill=body)
    return img.filter(ImageFilter.GaussianBlur(0.4))


def main() -> None:
    save_png(OUT / "grass_bg.png", make_grass_bg())
    wolves = {
        "wolf_scout.png": (56, (110, 110, 120), (90, 90, 100)),
        "wolf_warrior.png": (64, (130, 85, 55), (100, 65, 40)),
        "wolf_tank.png": (72, (70, 65, 75), (55, 50, 60)),
        "wolf_boss.png": (80, (150, 40, 40), (110, 30, 30)),
    }
    for name, (size, body, accent) in wolves.items():
        body_rgba = (*body, 255)
        accent_rgba = (*accent, 255)
        img = make_wolf(size, body_rgba, accent_rgba)
        img.save(OUT / name, "PNG")
        print(f"wrote {name} {size}x{size}")
    print("wrote grass_bg.png 1280x720")


if __name__ == "__main__":
    main()
