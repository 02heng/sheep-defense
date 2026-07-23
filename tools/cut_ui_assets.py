#!/usr/bin/env python3
"""Cut parchment / buttons out of Agnes ranch UI composites (transparent BG)."""

from __future__ import annotations

from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / "assets" / "sprites" / "_raw"
UI = ROOT / "assets" / "sprites" / "ui"


def load_raw(stem: str) -> Image.Image:
	for p in (RAW / f"{stem}_raw.png", RAW / f"{stem}.png"):
		if p.exists():
			return Image.open(p).convert("RGBA")
	raise FileNotFoundError(stem)


def save(im: Image.Image, name: str) -> None:
	UI.mkdir(parents=True, exist_ok=True)
	path = UI / name
	im.save(path)
	arr = np.array(im)
	print(f"  {name}: {im.size}, transparent={100.0 * (arr[:, :, 3] < 128).mean():.1f}%")


def flood(mask: np.ndarray, seed: tuple[int, int]) -> np.ndarray:
	h, w = mask.shape
	vis = np.zeros((h, w), dtype=bool)
	q: deque[tuple[int, int]] = deque([seed])
	while q:
		y, x = q.popleft()
		if y < 0 or x < 0 or y >= h or x >= w or vis[y, x] or not mask[y, x]:
			continue
		vis[y, x] = True
		q.extend(((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)))
	return vis


def crop_alpha(arr: np.ndarray, pad: int = 2) -> Image.Image:
	ys, xs = np.where(arr[:, :, 3] > 0)
	y0, y1 = max(0, int(ys.min()) - pad), min(arr.shape[0], int(ys.max()) + pad + 1)
	x0, x1 = max(0, int(xs.min()) - pad), min(arr.shape[1], int(xs.max()) + pad + 1)
	return Image.fromarray(arr[y0:y1, x0:x1])


def cut_panel() -> None:
	print("panel")
	im = load_raw("ui_panel_wood").resize((256, 256), Image.Resampling.NEAREST)
	arr = np.array(im).astype(np.float32)
	r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
	light = (r + g + b) / 3.0
	mx = np.maximum(np.maximum(r, g), b)
	mn = np.minimum(np.minimum(r, g), b)
	sat = (mx - mn) / (mx + 1e-3)
	h, w = light.shape
	yy, xx = np.mgrid[0:h, 0:w]
	dist = np.sqrt(((yy - h / 2) / (h / 2)) ** 2 + ((xx - w / 2) / (w / 2)) ** 2)
	# Beige parchment (not dark carved wood frame)
	beige = (light > 135) & (sat < 0.48) & (r > 125) & (g > 105) & (b > 80) & (r + 5 >= g) & (g + 10 >= b)
	beige |= (light > 150) & (sat < 0.35) & (r > 140) & (dist < 0.9)
	mask = beige & (dist < 0.9)
	# Drop obvious dark frame
	mask &= ~((light < 115) & (sat > 0.2) & (r > g) & (g > b))
	seed = (h // 2, w // 2)
	if not mask[seed]:
		ys, xs = np.where(mask)
		i = int(np.argmin((ys - seed[0]) ** 2 + (xs - seed[1]) ** 2))
		seed = (int(ys[i]), int(xs[i]))
	vis = flood(mask, seed)
	out = arr.copy()
	out[:, :, 3] = np.where(vis, 255, 0)
	crop = crop_alpha(out.astype(np.uint8), 3).resize((200, 200), Image.Resampling.NEAREST)
	save(crop, "ui_panel_parchment.png")
	save(crop, "ui_panel_wood.png")


def cut_primary() -> None:
	print("primary button")
	im = load_raw("ui_button_primary").resize((256, 80), Image.Resampling.NEAREST)
	arr = np.array(im).astype(np.float32)
	r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
	bg = np.median([arr[0, 0, :3], arr[0, -1, :3], arr[-1, 0, :3], arr[-1, -1, :3]], axis=0)
	dist = np.linalg.norm(arr[:, :, :3] - bg, axis=2)
	is_green = (g > r + 12) & (g > b + 8) & (g > 85)
	# Keep green rim + anything dissimilar from corner fill, but drop attached brown slab
	mask = (dist > 26) | is_green
	h, w = mask.shape
	# Prefer seed on green rim
	ys, xs = np.where(is_green)
	if len(ys):
		i = int(np.argmin((ys - h / 2) ** 2 + (xs - w / 2) ** 2))
		seed = (int(ys[i]), int(xs[i]))
	else:
		seed = (h // 2, w // 2)
	vis = flood(mask, seed)
	# Remove leftover flat tan / dark brown slab outside green: if far from green and brownish
	if len(ys):
		# distance to nearest green
		from scipy import ndimage  # optional

		try:
			inv = ~is_green
			# simple: clear pixels that are dark-brown and not near green
			near = np.zeros_like(vis)
			q: deque[tuple[int, int]] = deque(list(zip(ys.tolist(), xs.tolist())))
			seen = set()
			while q:
				y, x = q.popleft()
				if (y, x) in seen:
					continue
				seen.add((y, x))
				if abs(y) > 200:
					continue
				for dy in range(-4, 5):
					for dx in range(-4, 5):
						ny, nx = y + dy, x + dx
						if 0 <= ny < h and 0 <= nx < w:
							near[ny, nx] = True
			brown_slab = vis & (~near) & (r > 80) & (g > 50) & (b < r) & (dist < 90) & ~is_green
			# also thick dark shadow attached bottom-right outside green
			dark_out = vis & (~near) & ((r + g + b) / 3 < 100)
			vis &= ~(brown_slab | dark_out)
		except Exception:
			pass
	# Fallback without scipy: shrink by requiring green connectivity for outer pixels
	out = arr.copy()
	out[:, :, 3] = np.where(vis, 255, 0)
	# Clean: remove pixels whose 5x5 neighborhood has no green and is darker brown
	vis2 = vis.copy()
	for y, x in zip(*np.where(vis)):
		if is_green[y, x]:
			continue
		y0, y1 = max(0, y - 5), min(h, y + 6)
		x0, x1 = max(0, x - 5), min(w, x + 6)
		if not is_green[y0:y1, x0:x1].any() and ((r[y, x] + g[y, x] + b[y, x]) / 3 < 120):
			vis2[y, x] = False
	out[:, :, 3] = np.where(vis2, 255, 0)
	save(crop_alpha(out.astype(np.uint8), 1), "ui_button_primary.png")


def cut_secondary() -> None:
	print("secondary button")
	im = load_raw("ui_button_secondary").resize((256, 80), Image.Resampling.NEAREST)
	arr = np.array(im).astype(np.float32)
	light = arr[:, :, 0:3].sum(axis=2) / 3.0
	dark = light < 72
	ys, xs = np.where(dark & (np.arange(80)[:, None] > 12) & (np.arange(80)[:, None] < 68))
	# Fix indexing
	yy, xx = np.where(dark)
	keep = (yy > 12) & (yy < 68) & (xx > 20) & (xx < 236)
	yy, xx = yy[keep], xx[keep]
	if len(yy) == 0:
		print("  FAILED: no outline")
		return
	y0, y1 = int(yy.min()), int(yy.max())
	x0, x1 = int(xx.min()), int(xx.max())
	sub = arr[y0 : y1 + 1, x0 : x1 + 1].copy()
	hh, ww = sub.shape[:2]
	border = sub[:, :, 0:3].sum(axis=2) / 3.0 < 75
	inside = np.zeros((hh, ww), dtype=bool)
	q: deque[tuple[int, int]] = deque([(hh // 2, ww // 2)])
	while q:
		y, x = q.popleft()
		if y < 0 or x < 0 or y >= hh or x >= ww or inside[y, x]:
			continue
		inside[y, x] = True
		if border[y, x]:
			continue
		q.extend(((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)))
	sub[:, :, 3] = np.where(inside, 255, 0)
	save(Image.fromarray(sub.astype(np.uint8)), "ui_button_secondary.png")


def main() -> None:
	cut_panel()
	cut_primary()
	cut_secondary()
	print("done")


if __name__ == "__main__":
	main()
