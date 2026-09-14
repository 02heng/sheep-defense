#!/usr/bin/env python3
"""Generate game sprites and VFX via Agnes AI, chroma-key, and resize for Godot."""

from __future__ import annotations

import argparse
import base64
import io
import json
import re
import sys
import time
from dataclasses import dataclass, field
from pathlib import Path

import numpy as np
import requests
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
RAW_DIR = ROOT / "assets" / "sprites" / "_raw"
OUT_DIR = ROOT / "assets" / "sprites"
SETTINGS_PATH = Path.home() / "AppData" / "Roaming" / "Cursor" / "User" / "settings.json"
API_URL = "https://apihub.agnes-ai.com/v1/images/generations"

PIXEL_ART = (
    "pixel art style, crisp visible pixels, retro 16-bit SNES aesthetic, "
    "limited color palette, no anti-aliasing blur, no smooth gradients, game sprite"
)

SPRITE_STYLE = (
    "2D top-down tower defense game sprite, pastoral fantasy, ONLY the single subject, "
    "no environment, no buildings, no trees, no ground, no scene, "
    + PIXEL_ART + ", "
    "centered on perfectly flat solid magenta chroma key background exactly #FF00FF, "
    "clean silhouette, no text, no watermark, game asset icon"
)

VFX_STYLE = (
    "2D top-down game VFX sprite, magical combat effect, ONLY the effect element, "
    "no characters, no UI, " + PIXEL_ART + ", "
    "centered on perfectly flat solid magenta #FF00FF chroma key background, "
    "glowing energy pixels, no text, single frame"
)

BG_STYLE = (
    "2D top-down pixel art game map background, lush green pastoral meadow grass ONLY, "
    + PIXEL_ART + ", "
    "soft repeating grass tufts in 2-3 green shades, warm cozy field, seamless tileable texture, "
    "even lighting, NO sky NO horizon NO hills NO trees NO flowers NO rocks NO paths NO water, "
    "full frame flat grass ground, Stardew Valley style field tile"
)

SHEET_STYLE = (
    "2D top-down tower defense game character SPRITE SHEET, pastoral fantasy, "
    + PIXEL_ART + ", "
    "Mario-style spritesheet with equal-sized animation frames in a perfect grid, "
    "ONLY the same character repeated with different poses, no environment, no text, "
    "flat solid magenta chroma key background exactly #FF00FF, clean silhouette, game asset"
)


@dataclass
class AssetSpec:
    name: str
    prompt: str
    size: str
    target_size: tuple[int, int]
    output: str
    use_chroma: bool = True
    style: str = SPRITE_STYLE
    subdir: str = ""


@dataclass
class SheetSpec:
    """One API image -> horizontal/ grid sprite sheet -> split & crop frames (Mario-style)."""

    name: str
    prompt: str
    size: str
    columns: int
    rows: int
    frame_size: tuple[int, int]
    output: str
    style: str = SHEET_STYLE
    subdir: str = "wolves"
    use_chroma: bool = True


def _out_path(spec: AssetSpec) -> Path:
    base = OUT_DIR / spec.subdir if spec.subdir else OUT_DIR
    return base / spec.output


def _sheet_out_path(spec: SheetSpec) -> Path:
    base = OUT_DIR / spec.subdir if spec.subdir else OUT_DIR
    return base / spec.output


ASSETS: list[AssetSpec] = [
    AssetSpec(
        "sheep",
        "cute fluffy white sheep, top-down view, round body, small black face, pastoral",
        "512x512",
        (64, 64),
        "sheep.png",
    ),
    AssetSpec(
        "wolf_scout",
        "slim gray wolf scout predator, top-down view, agile, smaller wolf",
        "512x512",
        (56, 56),
        "wolf_scout.png",
    ),
    AssetSpec(
        "wolf_warrior",
        "medium brown wolf warrior, top-down view, muscular scarred fur",
        "512x512",
        (64, 64),
        "wolf_warrior.png",
    ),
    AssetSpec(
        "wolf_tank",
        "large dark armored wolf tank, top-down view, heavy bulky build",
        "512x512",
        (72, 72),
        "wolf_tank.png",
    ),
    AssetSpec(
        "wolf_boss",
        "massive alpha wolf boss with glowing red eyes, top-down view, menacing",
        "512x512",
        (80, 80),
        "wolf_boss.png",
    ),
    AssetSpec(
        "tower_arrow",
        "wooden arrow tower with green roof and archer platform, top-down view, medieval pastoral",
        "512x512",
        (80, 80),
        "tower_arrow.png",
    ),
    AssetSpec(
        "tower_cannon",
        "stone cannon tower with bronze cannon barrel on top, top-down view, gray stone base",
        "512x512",
        (80, 80),
        "tower_cannon.png",
    ),
    AssetSpec(
        "tower_shock",
        "blue electric shockwave tower, glowing crystal orb on stone pedestal, top-down view",
        "512x512",
        (80, 80),
        "tower_shock.png",
    ),
    AssetSpec(
        "arrow",
        "wooden arrow projectile with metal tip pointing right, small game icon",
        "512x512",
        (20, 10),
        "arrow.png",
    ),
    AssetSpec(
        "arrow_fast",
        "short thin wooden dart arrow pointing right, speed projectile, small game icon",
        "512x512",
        (16, 8),
        "arrow_fast.png",
    ),
    AssetSpec(
        "arrow_heavy",
        "thick heavy war arrow with broad metal tip pointing right, small game icon",
        "512x512",
        (24, 12),
        "arrow_heavy.png",
    ),
    AssetSpec(
        "thorn_spike",
        "green thorn spike projectile pointing right, sharp briar dart, small game icon",
        "512x512",
        (18, 10),
        "thorn_spike.png",
    ),
    AssetSpec(
        "catapult_rock",
        "gray stone boulder projectile, rough rock chunk, small game icon",
        "512x512",
        (28, 28),
        "catapult_rock.png",
    ),
    AssetSpec(
        "tower_arrow_speed",
        "wooden rapid-fire arrow tower with spinning quiver and lighter green roof, top-down, agile archer platform",
        "512x512",
        (80, 80),
        "tower_arrow_speed.png",
    ),
    AssetSpec(
        "tower_arrow_range",
        "tall wooden longbow tower with extended lookout and longbow, top-down, slender green roof",
        "512x512",
        (80, 80),
        "tower_arrow_range.png",
    ),
    AssetSpec(
        "tower_arrow_power",
        "reinforced wooden heavy arrow tower with thick beams and large war bow, top-down, sturdy green roof",
        "512x512",
        (80, 80),
        "tower_arrow_power.png",
    ),
    AssetSpec(
        "tower_thorn",
        "briar thorn defense tower covered in green spikes and vines, top-down, wooden base with thorn crown",
        "512x512",
        (80, 80),
        "tower_thorn.png",
    ),
    AssetSpec(
        "tower_catapult",
        "wooden catapult siege tower with stone bucket arm, top-down, pastoral medieval",
        "512x512",
        (80, 80),
        "tower_catapult.png",
    ),
    AssetSpec(
        "tower_cannon_speed",
        "stone rapid-fire cannon tower with dual small barrels, top-down, gray stone",
        "512x512",
        (80, 80),
        "tower_cannon_speed.png",
    ),
    AssetSpec(
        "tower_cannon_range",
        "tall stone long-range cannon tower with long barrel, top-down",
        "512x512",
        (80, 80),
        "tower_cannon_range.png",
    ),
    AssetSpec(
        "tower_cannon_power",
        "heavy reinforced stone siege cannon tower, huge barrel, top-down",
        "512x512",
        (80, 80),
        "tower_cannon_power.png",
    ),
    AssetSpec(
        "tower_grenade",
        "stone mortar grenade tower with bomb launcher cup, top-down, explosive markings",
        "512x512",
        (80, 80),
        "tower_grenade.png",
    ),
    AssetSpec(
        "tower_gas_cannon",
        "stone poison gas cannon tower with green toxic barrel vents, top-down",
        "512x512",
        (80, 80),
        "tower_gas_cannon.png",
    ),
    AssetSpec(
        "tower_shock_speed",
        "fast pulsing electric crystal tower, rapid spark coils, top-down blue glow",
        "512x512",
        (80, 80),
        "tower_shock_speed.png",
    ),
    AssetSpec(
        "tower_shock_range",
        "wide-area electric shock tower with large crystal dish, top-down",
        "512x512",
        (80, 80),
        "tower_shock_range.png",
    ),
    AssetSpec(
        "tower_shock_power",
        "heavy electric shock tower with thick lightning core, top-down intense blue",
        "512x512",
        (80, 80),
        "tower_shock_power.png",
    ),
    AssetSpec(
        "tower_chain_shock",
        "chain lightning tower with forked copper conductors, top-down electric arcs",
        "512x512",
        (80, 80),
        "tower_chain_shock.png",
    ),
    AssetSpec(
        "tower_stasis",
        "stasis freeze tower with icy crystal orb and frost rings, top-down",
        "512x512",
        (80, 80),
        "tower_stasis.png",
    ),
    AssetSpec(
        "cannonball",
        "iron cannonball projectile, round dark metal sphere, small icon",
        "512x512",
        (24, 24),
        "cannonball.png",
    ),
    # Distinct attack projectiles per tower evolution / element
    AssetSpec(
        "arrow_fire",
        "wooden arrow wrapped in orange flame pointing right, fire projectile, small game icon",
        "512x512",
        (22, 12),
        "arrow_fire.png",
    ),
    AssetSpec(
        "arrow_ice",
        "crystal ice arrow with cyan frost tip pointing right, ice projectile, small game icon",
        "512x512",
        (22, 12),
        "arrow_ice.png",
    ),
    AssetSpec(
        "arrow_lightning",
        "yellow electric lightning bolt arrow pointing right, crackling projectile, small game icon",
        "512x512",
        (22, 12),
        "arrow_lightning.png",
    ),
    AssetSpec(
        "cannonball_fast",
        "small sleek iron cannonball with cyan speed streaks, rapid-fire projectile, small icon",
        "512x512",
        (20, 20),
        "cannonball_fast.png",
    ),
    AssetSpec(
        "cannonball_heavy",
        "large spiked iron cannonball, heavy siege projectile, small icon",
        "512x512",
        (30, 30),
        "cannonball_heavy.png",
    ),
    AssetSpec(
        "cannonball_range",
        "polished brass long-range cannonball with finned tail, small icon",
        "512x512",
        (24, 24),
        "cannonball_range.png",
    ),
    AssetSpec(
        "grenade_bomb",
        "round iron bomb grenade with lit fuse and orange spark, explosive projectile, small icon",
        "512x512",
        (26, 26),
        "grenade_bomb.png",
    ),
    AssetSpec(
        "gas_orb",
        "translucent green toxic gas orb bubble, poison projectile, small icon",
        "512x512",
        (26, 26),
        "gas_orb.png",
    ),
    AssetSpec(
        "cannonball_explosive",
        "red-hot explosive cannonball with cracks and fire glow, small icon",
        "512x512",
        (26, 26),
        "cannonball_explosive.png",
    ),
    AssetSpec(
        "cannonball_poison",
        "purple-green venom coated cannonball dripping poison, small icon",
        "512x512",
        (26, 26),
        "cannonball_poison.png",
    ),
    AssetSpec(
        "cannonball_shock",
        "yellow electric charged cannonball with spark arcs, stun projectile, small icon",
        "512x512",
        (26, 26),
        "cannonball_shock.png",
    ),
    AssetSpec(
        "stasis_shard",
        "cyan ice crystal shard projectile pointing right, frost magic bolt, small icon",
        "512x512",
        (22, 14),
        "stasis_shard.png",
    ),
    AssetSpec(
        "chain_bolt",
        "blue-white chain lightning bolt zig-zag projectile pointing right, small icon",
        "512x512",
        (24, 12),
        "chain_bolt.png",
    ),
    AssetSpec(
        "cave",
        "dark rocky wolf cave entrance hole, mossy stones around opening, top-down view",
        "768x512",
        (160, 120),
        "cave.png",
    ),
    AssetSpec(
        "fence_post",
        "single wooden fence post segment, brown timber barrier piece, top-down view",
        "512x512",
        (48, 48),
        "fence.png",
    ),
    AssetSpec(
        "grass_bg",
        "seamless top-down pixel grass meadow tile, soft green pasture with subtle tuft variation, "
        "no objects no sky, full frame grass only, game map background",
        "1024x576",
        (1280, 720),
        "grass_bg.png",
        use_chroma=False,
        style=BG_STYLE,
    ),
]

SPEC_STYLE = (
    "2D top-down tower defense game sprite, pastoral fantasy, pure craftsmanship upgrade path, "
    "NO elemental colors (no fire ice lightning poison frost), ONLY structural reinforcement and gold trim, "
    + PIXEL_ART + ", "
    "no environment, centered on perfectly flat solid magenta chroma key background exactly #FF00FF, "
    "clean silhouette, no text, no watermark, game asset icon"
)

SPEC_ASSETS: list[AssetSpec] = [
    # Arrow specialization I–V
    AssetSpec(
        "tower_arrow_spec_1",
        "wooden arrow tower with light craftsmanship upgrades: tighter bowstring, small gold brackets, neat green roof, top-down",
        "512x512", (80, 80), "tower_arrow_spec_1.png", style=SPEC_STYLE,
    ),
    AssetSpec(
        "tower_arrow_spec_2",
        "wooden arrow tower with thicker beams, larger quiver rack, reinforced green roof shingles, gold trim, top-down",
        "512x512", (80, 80), "tower_arrow_spec_2.png", style=SPEC_STYLE,
    ),
    AssetSpec(
        "tower_arrow_spec_3",
        "masterwork wooden arrow tower with dual quivers, steel-banded posts, ornate green roof, gold accents, top-down",
        "512x512", (80, 80), "tower_arrow_spec_3.png", style=SPEC_STYLE,
    ),
    AssetSpec(
        "tower_arrow_spec_4",
        "elite wooden arrow tower with heavy war-bow frame, stacked ammo crates, bronze and gold fittings, top-down",
        "512x512", (80, 80), "tower_arrow_spec_4.png", style=SPEC_STYLE,
    ),
    AssetSpec(
        "tower_arrow_spec_5",
        "legendary craftsmanship arrow tower, fully gold-reinforced wooden keep, massive composite bow, ornate green crown roof, top-down",
        "512x512", (80, 80), "tower_arrow_spec_5.png", style=SPEC_STYLE,
    ),
    # Cannon specialization I–V
    AssetSpec(
        "tower_cannon_spec_1",
        "stone cannon tower with mild reinforcement: short iron bands on barrel, tidy ammo pile, top-down gray stone",
        "512x512", (80, 80), "tower_cannon_spec_1.png", style=SPEC_STYLE,
    ),
    AssetSpec(
        "tower_cannon_spec_2",
        "stone cannon tower with longer barrel, reinforced carriage wheels, more cannonballs stacked, gold rivets, top-down",
        "512x512", (80, 80), "tower_cannon_spec_2.png", style=SPEC_STYLE,
    ),
    AssetSpec(
        "tower_cannon_spec_3",
        "masterwork stone cannon tower with thick plated barrel, steel wheels, large ammo crates, brass fittings, top-down",
        "512x512", (80, 80), "tower_cannon_spec_3.png", style=SPEC_STYLE,
    ),
    AssetSpec(
        "tower_cannon_spec_4",
        "elite heavy cannon tower with oversized reinforced muzzle, dual ammo racks, gold-trimmed stone base, top-down",
        "512x512", (80, 80), "tower_cannon_spec_4.png", style=SPEC_STYLE,
    ),
    AssetSpec(
        "tower_cannon_spec_5",
        "legendary siege cannon tower, massive gold-banded barrel, fortress pedestal, stacked munitions, top-down",
        "512x512", (80, 80), "tower_cannon_spec_5.png", style=SPEC_STYLE,
    ),
    # Shock specialization I–V
    AssetSpec(
        "tower_shock_spec_1",
        "shock pulse tower with one copper coil ring, wooden/stone base, pale blue-gray core (not elemental frost), top-down",
        "512x512", (80, 80), "tower_shock_spec_1.png", style=SPEC_STYLE,
    ),
    AssetSpec(
        "tower_shock_spec_2",
        "shock pulse tower with two stacked copper coils, thicker iron core, reinforced platform, gold bolts, top-down",
        "512x512", (80, 80), "tower_shock_spec_2.png", style=SPEC_STYLE,
    ),
    AssetSpec(
        "tower_shock_spec_3",
        "masterwork shock tower with triple coils, bright iron core, brass plates, sturdy ranch pedestal, top-down",
        "512x512", (80, 80), "tower_shock_spec_3.png", style=SPEC_STYLE,
    ),
    AssetSpec(
        "tower_shock_spec_4",
        "elite shock tower with dense coil nest, glowing metal core (neutral white-gold), heavy gold fittings, top-down",
        "512x512", (80, 80), "tower_shock_spec_4.png", style=SPEC_STYLE,
    ),
    AssetSpec(
        "tower_shock_spec_5",
        "legendary craftsmanship shock tower, towering coil stack, radiant white-gold core, ornate gold ranch keep, top-down",
        "512x512", (80, 80), "tower_shock_spec_5.png", style=SPEC_STYLE,
    ),
]

UPGRADE_STYLE = (
    "2D top-down tower defense game sprite, pastoral fantasy, clear upgrade evolution of the base tower design, "
    "keep same footprint and stone pedestal but add visible new elemental power, ONLY the tower, "
    + PIXEL_ART + ", "
    "no environment, centered on perfectly flat solid magenta chroma key background exactly #FF00FF, "
    "clean silhouette, no text, no watermark, game asset icon"
)

UPGRADE_ASSETS: list[AssetSpec] = [
    AssetSpec(
        "tower_arrow_upgrade_attribute",
        "upgraded wooden arrow tower with golden reinforced platform and sharper green roof, enhanced base design",
        "512x512",
        (80, 80),
        "tower_arrow_upgrade_attribute.png",
        style=UPGRADE_STYLE,
    ),
    AssetSpec(
        "tower_arrow_upgrade_fire",
        "wooden arrow tower with red fire brazier and flaming arrows on roof, fire element upgrade",
        "512x512",
        (80, 80),
        "tower_arrow_upgrade_fire.png",
        style=UPGRADE_STYLE,
    ),
    AssetSpec(
        "tower_arrow_upgrade_ice",
        "wooden arrow tower with cyan ice crystals and frost aura, ice element upgrade",
        "512x512",
        (80, 80),
        "tower_arrow_upgrade_ice.png",
        style=UPGRADE_STYLE,
    ),
    AssetSpec(
        "tower_arrow_upgrade_lightning",
        "wooden arrow tower with yellow lightning rod and electric sparks, lightning element upgrade",
        "512x512",
        (80, 80),
        "tower_arrow_upgrade_lightning.png",
        style=UPGRADE_STYLE,
    ),
    AssetSpec(
        "tower_cannon_upgrade_attribute",
        "upgraded stone cannon tower with reinforced bronze barrel and golden trim, enhanced base design",
        "512x512",
        (80, 80),
        "tower_cannon_upgrade_attribute.png",
        style=UPGRADE_STYLE,
    ),
    AssetSpec(
        "tower_cannon_upgrade_explosive",
        "stone cannon tower with red explosive shells and blast vents, explosive element upgrade",
        "512x512",
        (80, 80),
        "tower_cannon_upgrade_explosive.png",
        style=UPGRADE_STYLE,
    ),
    AssetSpec(
        "tower_cannon_upgrade_poison",
        "stone cannon tower with green poison vials and toxic mist, poison element upgrade",
        "512x512",
        (80, 80),
        "tower_cannon_upgrade_poison.png",
        style=UPGRADE_STYLE,
    ),
    AssetSpec(
        "tower_cannon_upgrade_shock",
        "stone cannon tower with yellow electric coils and stun capacitor, shock element upgrade",
        "512x512",
        (80, 80),
        "tower_cannon_upgrade_shock.png",
        style=UPGRADE_STYLE,
    ),
    AssetSpec(
        "tower_shock_upgrade_attribute",
        "upgraded blue shock tower with larger crystal orb and brighter electric arcs, enhanced base design",
        "512x512",
        (80, 80),
        "tower_shock_upgrade_attribute.png",
        style=UPGRADE_STYLE,
    ),
    AssetSpec(
        "tower_shock_upgrade_stun",
        "blue shock tower with yellow paralysis lightning ring around crystal, stun element upgrade",
        "512x512",
        (80, 80),
        "tower_shock_upgrade_stun.png",
        style=UPGRADE_STYLE,
    ),
    AssetSpec(
        "tower_shock_upgrade_slow",
        "blue shock tower with pale cyan frost ring and ice shards, frost slow element upgrade",
        "512x512",
        (80, 80),
        "tower_shock_upgrade_slow.png",
        style=UPGRADE_STYLE,
    ),
    AssetSpec(
        "tower_shock_upgrade_burn",
        "blue shock tower with purple plasma core and orange plasma flames, plasma burn element upgrade",
        "512x512",
        (80, 80),
        "tower_shock_upgrade_burn.png",
        style=UPGRADE_STYLE,
    ),
    AssetSpec(
        "ui_sell_coin",
        "shiny gold coin icon with small red downward arrow, sell refund game UI button sprite",
        "512x512",
        (48, 48),
        "ui_sell_coin.png",
    ),
]

VFX_ASSETS: list[AssetSpec] = [
    AssetSpec(
        "vfx_muzzle_flash",
        "bright yellow-white muzzle flash burst, star shape, gunfire spark",
        "512x512",
        (96, 96),
        "muzzle_flash.png",
        style=VFX_STYLE,
        subdir="vfx",
    ),
    AssetSpec(
        "vfx_explosion",
        "orange fiery explosion ring with sparks, cannon blast impact",
        "512x512",
        (128, 128),
        "explosion.png",
        style=VFX_STYLE,
        subdir="vfx",
    ),
    AssetSpec(
        "vfx_shock_wave",
        "blue electric shockwave expanding ring, lightning arc energy pulse",
        "512x512",
        (160, 160),
        "shock_wave.png",
        style=VFX_STYLE,
        subdir="vfx",
    ),
    AssetSpec(
        "vfx_fire_hit",
        "orange red fire burst impact, flame particles splash",
        "512x512",
        (96, 96),
        "fire_hit.png",
        style=VFX_STYLE,
        subdir="vfx",
    ),
    AssetSpec(
        "vfx_ice_hit",
        "cyan ice crystal burst impact, frost shards splash",
        "512x512",
        (96, 96),
        "ice_hit.png",
        style=VFX_STYLE,
        subdir="vfx",
    ),
    AssetSpec(
        "vfx_lightning",
        "bright blue-yellow lightning bolt strike, electric zigzag",
        "512x512",
        (128, 128),
        "lightning.png",
        style=VFX_STYLE,
        subdir="vfx",
    ),
    AssetSpec(
        "vfx_poison_cloud",
        "green toxic poison gas cloud puff, swirling venom mist",
        "512x512",
        (128, 128),
        "poison_cloud.png",
        style=VFX_STYLE,
        subdir="vfx",
    ),
    AssetSpec(
        "vfx_shock_ring",
        "yellow electric stun ring sparks, short circuit energy burst",
        "512x512",
        (96, 96),
        "shock_ring.png",
        style=VFX_STYLE,
        subdir="vfx",
    ),
    AssetSpec(
        "vfx_arrow_trail",
        "small golden arrow motion trail streak, faint spark dust",
        "512x512",
        (48, 48),
        "arrow_trail.png",
        style=VFX_STYLE,
        subdir="vfx",
    ),
    AssetSpec(
        "vfx_arrow_trail_fast",
        "short cyan-white speed streak trail, rapid dart motion blur, tiny",
        "512x512",
        (48, 24),
        "arrow_trail_fast.png",
        style=VFX_STYLE,
        subdir="vfx",
    ),
    AssetSpec(
        "vfx_arrow_impact_heavy",
        "brown impact shock dust burst, heavy arrow hit crack, small",
        "512x512",
        (80, 80),
        "arrow_impact_heavy.png",
        style=VFX_STYLE,
        subdir="vfx",
    ),
    AssetSpec(
        "vfx_thorn_burst",
        "green thorn spike burst explosion, briar needles flying outward",
        "512x512",
        (96, 96),
        "thorn_burst.png",
        style=VFX_STYLE,
        subdir="vfx",
    ),
    AssetSpec(
        "vfx_catapult_dust",
        "brown rocky dust cloud impact, stone smash debris burst",
        "512x512",
        (112, 112),
        "catapult_dust.png",
        style=VFX_STYLE,
        subdir="vfx",
    ),
    AssetSpec(
        "vfx_apex_arrow_bloom",
        "ornate golden magical arrow bloom impact, radiant petal sparks, glamorous",
        "512x512",
        (112, 112),
        "apex_arrow_bloom.png",
        style=VFX_STYLE,
        subdir="vfx",
    ),
]

WOLF_SHEET_ASSETS: list[SheetSpec] = [
    SheetSpec(
        "wolf_scout_walk_sheet",
        (
            "slim gray wolf scout walk cycle, EXACTLY 4 frames in ONE horizontal row only, "
            "no second row, no grid, no duplicate wolves per cell, top-down view, equal frame size"
        ),
        "1024x256",
        4,
        1,
        (72, 72),
        "wolf_scout_walk.png",
        style=SHEET_STYLE,
    ),
    SheetSpec(
        "wolf_scout_carry_sheet",
        (
            "slim gray wolf scout carrying prey, exactly 2 frames in one horizontal row, "
            "top-down view, trotting while holding something, equal frame size"
        ),
        "512x256",
        2,
        1,
        (72, 72),
        "wolf_scout_carry.png",
        style=SHEET_STYLE,
    ),
    SheetSpec(
        "wolf_warrior_walk_sheet",
        (
            "medium brown wolf warrior walk cycle, exactly 4 frames in one horizontal row, "
            "top-down muscular wolf, equal frame size"
        ),
        "1024x256",
        4,
        1,
        (80, 80),
        "wolf_warrior_walk.png",
        style=SHEET_STYLE,
    ),
    SheetSpec(
        "wolf_warrior_carry_sheet",
        "medium brown wolf warrior carrying prey, 2 frames horizontal row, top-down, equal frames",
        "512x256",
        2,
        1,
        (80, 80),
        "wolf_warrior_carry.png",
        style=SHEET_STYLE,
    ),
    SheetSpec(
        "wolf_tank_walk_sheet",
        "large dark armored wolf tank walk cycle, 4 frames horizontal row, top-down heavy wolf",
        "1024x256",
        4,
        1,
        (88, 88),
        "wolf_tank_walk.png",
        style=SHEET_STYLE,
    ),
    SheetSpec(
        "wolf_tank_carry_sheet",
        "large dark wolf tank carrying prey, 2 frames horizontal row, top-down",
        "512x256",
        2,
        1,
        (88, 88),
        "wolf_tank_carry.png",
        style=SHEET_STYLE,
    ),
    SheetSpec(
        "wolf_boss_walk_sheet",
        "massive alpha red-eyed wolf boss walk cycle, 4 frames horizontal row, top-down menacing",
        "1024x256",
        4,
        1,
        (96, 96),
        "wolf_boss_walk.png",
        style=SHEET_STYLE,
    ),
    SheetSpec(
        "wolf_boss_carry_sheet",
        "massive alpha wolf boss carrying prey, 2 frames horizontal row, top-down",
        "512x256",
        2,
        1,
        (96, 96),
        "wolf_boss_carry.png",
        style=SHEET_STYLE,
    ),
]

ALL_ASSETS = ASSETS + SPEC_ASSETS + UPGRADE_ASSETS + VFX_ASSETS

EVENT_BG_STYLE = (
    "2D top-down pixel art game map background, pastoral fantasy meadow ground ONLY, "
    + PIXEL_ART + ", "
    "full frame ground texture, soft tileable field, even lighting, "
    "NO sky NO horizon NO UI NO characters NO towers NO wolves, sparse mood props only if tiny"
)

EVENT_BG_ASSETS: list[AssetSpec] = [
    AssetSpec(
        "bg_rush",
        "urgent red-tinged grass meadow, warm crimson dust and hurried trampled grass patches",
        "1024x576",
        (1280, 720),
        "bg_rush.png",
        use_chroma=False,
        style=EVENT_BG_STYLE,
        subdir="bg",
    ),
    AssetSpec(
        "bg_alpha",
        "dark ominous meadow at dusk, deep green-black grass with cold shadows",
        "1024x576",
        (1280, 720),
        "bg_alpha.png",
        use_chroma=False,
        style=EVENT_BG_STYLE,
        subdir="bg",
    ),
    AssetSpec(
        "bg_fog",
        "foggy muted grey-green grass, soft mist patches, low visibility meadow",
        "1024x576",
        (1280, 720),
        "bg_fog.png",
        use_chroma=False,
        style=EVENT_BG_STYLE,
        subdir="bg",
    ),
    AssetSpec(
        "bg_relocate",
        "survey map meadow with faint blueprint grid lines on grass, teal planning tint",
        "1024x576",
        (1280, 720),
        "bg_relocate.png",
        use_chroma=False,
        style=EVENT_BG_STYLE,
        subdir="bg",
    ),
    AssetSpec(
        "bg_phase",
        "ghostly translucent pale grass, ethereal silver sheen on ground",
        "1024x576",
        (1280, 720),
        "bg_phase.png",
        use_chroma=False,
        style=EVENT_BG_STYLE,
        subdir="bg",
    ),
    AssetSpec(
        "bg_short_range",
        "tight compressed arena grass, darker border vignette feeling on meadow",
        "1024x576",
        (1280, 720),
        "bg_short_range.png",
        use_chroma=False,
        style=EVENT_BG_STYLE,
        subdir="bg",
    ),
    AssetSpec(
        "bg_siege",
        "scorched battlefield meadow, burnt grass patches and ash brown tones",
        "1024x576",
        (1280, 720),
        "bg_siege.png",
        use_chroma=False,
        style=EVENT_BG_STYLE,
        subdir="bg",
    ),
    AssetSpec(
        "bg_evasion",
        "darting motion-suggestive grass streaks, breezy swept meadow green",
        "1024x576",
        (1280, 720),
        "bg_evasion.png",
        use_chroma=False,
        style=EVENT_BG_STYLE,
        subdir="bg",
    ),
    AssetSpec(
        "bg_wander",
        "winding trail meadow with subtle curved dirt hints in grass",
        "1024x576",
        (1280, 720),
        "bg_wander.png",
        use_chroma=False,
        style=EVENT_BG_STYLE,
        subdir="bg",
    ),
    AssetSpec(
        "bg_relay",
        "linked chain-motif meadow, soft connected circle marks in grass",
        "1024x576",
        (1280, 720),
        "bg_relay.png",
        use_chroma=False,
        style=EVENT_BG_STYLE,
        subdir="bg",
    ),
    AssetSpec(
        "bg_portal",
        "rift-scarred meadow with faint purple portal glow rings on grass",
        "1024x576",
        (1280, 720),
        "bg_portal.png",
        use_chroma=False,
        style=EVENT_BG_STYLE,
        subdir="bg",
    ),
    AssetSpec(
        "bg_scatter",
        "pastoral meadow with many small dark burrow holes scattered at field edges, top-down game background",
        "1024x576",
        (1280, 720),
        "bg_scatter.png",
        use_chroma=False,
        style=EVENT_BG_STYLE,
        subdir="bg",
    ),
    AssetSpec(
        "bg_blood_moon",
        "blood-red moonlit meadow, crimson sky glow over green grass, ominous pastoral battlefield, top-down",
        "1024x576",
        (1280, 720),
        "bg_blood_moon.png",
        use_chroma=False,
        style=EVENT_BG_STYLE,
        subdir="bg",
    ),
    AssetSpec(
        "bg_ironhide",
        "rocky armored meadow with iron-gray stones and metallic glints in grass, top-down game background",
        "1024x576",
        (1280, 720),
        "bg_ironhide.png",
        use_chroma=False,
        style=EVENT_BG_STYLE,
        subdir="bg",
    ),
    AssetSpec(
        "bg_swarm",
        "overrun meadow packed with trampled grass trails and dense wolf-pack tracks, top-down",
        "1024x576",
        (1280, 720),
        "bg_swarm.png",
        use_chroma=False,
        style=EVENT_BG_STYLE,
        subdir="bg",
    ),
    AssetSpec(
        "bg_greed",
        "golden-tinted meadow with scattered coins and greed curse glow on grass, top-down pastoral",
        "1024x576",
        (1280, 720),
        "bg_greed.png",
        use_chroma=False,
        style=EVENT_BG_STYLE,
        subdir="bg",
    ),
    AssetSpec(
        "bg_fatigue",
        "dusty tired meadow under heavy yellow haze, wilted grass, top-down game background",
        "1024x576",
        (1280, 720),
        "bg_fatigue.png",
        use_chroma=False,
        style=EVENT_BG_STYLE,
        subdir="bg",
    ),
    AssetSpec(
        "bg_regen",
        "lush regenerating meadow with glowing green moss patches and life aura, top-down",
        "1024x576",
        (1280, 720),
        "bg_regen.png",
        use_chroma=False,
        style=EVENT_BG_STYLE,
        subdir="bg",
    ),
    AssetSpec(
        "bg_hunter",
        "hunting-ground meadow with claw marks and predator trails toward a wooden fort, top-down",
        "1024x576",
        (1280, 720),
        "bg_hunter.png",
        use_chroma=False,
        style=EVENT_BG_STYLE,
        subdir="bg",
    ),
    AssetSpec(
        "bg_eclipse",
        "eclipsed dark meadow under black-sun twilight, cool blue-purple shadows on grass, top-down",
        "1024x576",
        (1280, 720),
        "bg_eclipse.png",
        use_chroma=False,
        style=EVENT_BG_STYLE,
        subdir="bg",
    ),
    AssetSpec(
        "bg_frenzy",
        "chaotic wind-swept meadow with motion-blurred grass streaks, urgent orange sky, top-down",
        "1024x576",
        (1280, 720),
        "bg_frenzy.png",
        use_chroma=False,
        style=EVENT_BG_STYLE,
        subdir="bg",
    ),
    AssetSpec(
        "portal_gate",
        "top-down magical stone portal ring with swirling purple energy, single gate arch from above",
        "512x512",
        (64, 64),
        "portal_gate.png",
        use_chroma=True,
        style=SPRITE_STYLE,
    ),
]


def _build_combo_assets() -> list[AssetSpec]:
	"""Stat×element and morph×element tower bodies + projectiles (plan B)."""
	out: list[AssetSpec] = []
	stat_look = {
		"speed": ("rapid-fire agile", "thin fast dart"),
		"range": ("tall long-reach lookout", "long slender shaft"),
		"power": ("heavy reinforced siege", "thick heavy bolt"),
	}
	arrow_elems = {
		"fire": ("orange flames and embers", "flaming arrow"),
		"ice": ("cyan frost crystals", "icy crystal arrow"),
		"lightning": ("yellow electric sparks", "lightning bolt arrow"),
	}
	cannon_elems = {
		"explosive": ("red explosive cracks and blast markings", "red-hot explosive shell"),
		"poison": ("green-purple venom drips", "toxic venom orb shell"),
		"shock": ("yellow shock arcs", "electric charged shell"),
	}
	shock_elems = {
		"stun": ("bright white stun sparks", "stun spark bolt"),
		"slow": ("blue frost rings", "frost pulse shard"),
		"burn": ("orange plasma burn", "plasma burn spark"),
	}
	for line, elems, tower_base, proj_prefix, proj_size in [
		("arrow", arrow_elems, "wooden arrow tower", "arrow", (22, 12)),
		("cannon", cannon_elems, "stone cannon tower", "cannonball", (26, 26)),
		("shock", shock_elems, "crystal shock pulse tower", "shock", (22, 14)),
	]:
		for stat, (stat_desc, ammo_desc) in stat_look.items():
			for elem, (elem_desc, elem_ammo) in elems.items():
				tname = f"tower_{line}_{stat}_{elem}"
				out.append(
					AssetSpec(
						tname,
						f"{tower_base}, {stat_desc} variant with {elem_desc}, top-down, clearly different from other {line} variants",
						"512x512",
						(80, 80),
						f"{tname}.png",
						style=UPGRADE_STYLE,
					)
				)
				pname = f"{proj_prefix}_{stat}_{elem}"
				out.append(
					AssetSpec(
						pname,
						f"{ammo_desc} {elem_ammo} for {stat} {line} tower, pointing right if arrow-like, small game icon, unique silhouette",
						"512x512",
						proj_size,
						f"{pname}.png",
					)
				)
	morphs = [
		("thorn", ["fire", "ice", "lightning"], "briar thorn tower", "thorn", "green thorn spike dart", (18, 10)),
		("catapult", ["fire", "ice", "lightning"], "wooden catapult tower", "catapult", "hurled stone boulder", (28, 28)),
		("grenade", ["explosive", "poison", "shock"], "grenade mortar tower", "grenade", "round bomb grenade", (26, 26)),
		("gas_cannon", ["explosive", "poison", "shock"], "toxic gas cannon tower", "gas_cannon", "toxic gas orb", (26, 26)),
		("chain_shock", ["stun", "slow", "burn"], "chain lightning tower", "chain_shock", "chain lightning bolt", (24, 12)),
		("stasis", ["stun", "slow", "burn"], "stasis freeze tower", "stasis", "ice crystal shard", (22, 14)),
	]
	elem_flavor = {**arrow_elems, **cannon_elems, **shock_elems}
	for morph, elems, tower_desc, proj_key, proj_desc, proj_size in morphs:
		for elem in elems:
			flavor = elem_flavor[elem][0]
			tname = f"tower_{morph}_{elem}"
			out.append(
				AssetSpec(
					tname,
					f"{tower_desc} enchanted with {flavor}, top-down, morph silhouette preserved but element clearly visible",
					"512x512",
					(80, 80),
					f"{tname}.png",
					style=UPGRADE_STYLE,
				)
			)
			pname = f"{proj_key}_{elem}"
			out.append(
				AssetSpec(
					pname,
					f"{proj_desc} with {flavor}, unique {morph}+{elem} projectile, small game icon",
					"512x512",
					proj_size,
					f"{pname}.png",
				)
			)
	return out


COMBO_ASSETS = _build_combo_assets()

UI_STYLE = (
    "2D game UI texture, pastoral ranch, warm oak accents, soft painted edges, "
    "pixel art friendly, flat orthographic, "
    "ONLY the single UI element centered, "
    "NO text, NO letters, NO logos, NO characters, NO animals, UI skin asset"
)

UI_CHROMA = (
    UI_STYLE + ", "
    "centered on perfectly flat solid magenta chroma key background exactly #FF00FF, "
    "clean silhouette, transparent-ready cutout"
)

UI_ASSETS: list[AssetSpec] = [
    AssetSpec(
        "ui_panel_wood",
        "ONLY a square aged parchment paper sheet with torn deckled edges, beige stained paper, "
        "NO wooden frame, NO wood planks, NO border boards, single parchment card",
        "512x512",
        (200, 200),
        "ui_panel_parchment.png",
        use_chroma=True,
        style=UI_CHROMA,
        subdir="ui",
    ),
    AssetSpec(
        "ui_button_primary",
        "ONLY a horizontal wooden game UI button with thin green grass rim, warm oak plank face, "
        "NO background board, NO wall, single button cutout",
        "1024x512",
        (220, 64),
        "ui_button_primary.png",
        use_chroma=True,
        style=UI_CHROMA,
        subdir="ui",
    ),
    AssetSpec(
        "ui_button_secondary",
        "ONLY a small horizontal light birch wood UI button with dark outline, "
        "NO background planks, NO wall, single button cutout",
        "1024x512",
        (220, 64),
        "ui_button_secondary.png",
        use_chroma=True,
        style=UI_CHROMA,
        subdir="ui",
    ),
]

ICON_STYLE = (
    "2D game application icon, square composition, pastoral fantasy tower defense, "
    + PIXEL_ART + ", "
    "readable at tiny size, bold silhouette, soft rounded square green meadow frame, "
    "no text, no watermark, no UI chrome, centered subject"
)

ICON_ASSETS: list[AssetSpec] = [
    AssetSpec(
        "app_icon",
        (
            "cute fluffy white sheep face centered, big friendly eyes, soft wool tufts, "
            "tiny wooden fence hint behind sheep, warm cozy pastoral mood, "
            "solid leafy green background filling the square like a mobile game icon"
        ),
        "1024x1024",
        (256, 256),
        "icon.png",
        use_chroma=False,
        style=ICON_STYLE,
    ),
]

ALL_ASSETS = ASSETS + SPEC_ASSETS + UPGRADE_ASSETS + VFX_ASSETS + COMBO_ASSETS + EVENT_BG_ASSETS + UI_ASSETS + ICON_ASSETS


def load_api_key(explicit: str | None) -> str:
    if explicit:
        return explicit
    env = __import__("os").environ.get("AGNES_API_KEY") or __import__("os").environ.get("AGENES_API_KEY")
    if env:
        return env
    if SETTINGS_PATH.exists():
        text = SETTINGS_PATH.read_text(encoding="utf-8")
        match = re.search(r'"agenesAPIKey"\s*:\s*"([^"]+)"', text)
        if match:
            return match.group(1)
    raise SystemExit("No API key: set AGNES_API_KEY or agenesAPIKey in Cursor settings.json")


def chroma_key_magenta(image: Image.Image) -> Image.Image:
    arr = np.array(image.convert("RGBA"))
    r = arr[:, :, 0].astype(np.int16)
    g = arr[:, :, 1].astype(np.int16)
    b = arr[:, :, 2].astype(np.int16)

    pure_magenta = (r >= 200) & (g <= 80) & (b >= 200)
    hard_mask = (r >= 165) & (g <= 110) & (b >= 120) & (r - g > 45) & (b - g > 35)
    soft_mask = (
        (r > 120)
        & (g < 140)
        & (b > 100)
        & (np.abs(r - b) < 95)
        & (g < (r + b) * 0.42)
    )
    corners = np.array([
        arr[0, 0, :3], arr[0, -1, :3], arr[-1, 0, :3], arr[-1, -1, :3],
    ], dtype=np.float32)
    bg = corners.mean(axis=0)
    dist = np.sqrt(
        (arr[:, :, 0].astype(np.float32) - bg[0]) ** 2
        + (arr[:, :, 1].astype(np.float32) - bg[1]) ** 2
        + (arr[:, :, 2].astype(np.float32) - bg[2]) ** 2
    )
    flood_mask = dist < 62.0
    mask = pure_magenta | hard_mask | soft_mask | flood_mask

    alpha = Image.fromarray((~mask).astype(np.uint8) * 255)
    alpha = alpha.filter(ImageFilter.MinFilter(3))
    alpha = alpha.filter(ImageFilter.GaussianBlur(0.4))
    arr[:, :, 3] = np.array(alpha)
    return Image.fromarray(arr)


def trim_transparent(image: Image.Image, pad: int = 2) -> Image.Image:
    arr = np.array(image)
    alpha = arr[:, :, 3]
    ys, xs = np.where(alpha > 16)
    if len(xs) == 0:
        return image
    left, right = max(0, xs.min() - pad), min(arr.shape[1], xs.max() + pad + 1)
    top, bottom = max(0, ys.min() - pad), min(arr.shape[0], ys.max() + pad + 1)
    return image.crop((left, top, right, bottom))


def _find_sprite_blobs(image: Image.Image, min_pixels: int = 120) -> list[tuple[int, int, int, int]]:
    """Return bounding boxes (left, top, right, bottom) for opaque sprite blobs."""
    arr = np.array(image.convert("RGBA"))
    alpha = arr[:, :, 3] > 32
    h, w = alpha.shape
    visited = np.zeros_like(alpha, dtype=bool)
    blobs: list[tuple[int, int, int, int]] = []

    for y in range(h):
        for x in range(w):
            if not alpha[y, x] or visited[y, x]:
                continue
            stack = [(y, x)]
            visited[y, x] = True
            xs: list[int] = []
            ys: list[int] = []
            while stack:
                cy, cx = stack.pop()
                xs.append(cx)
                ys.append(cy)
                for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    ny, nx = cy + dy, cx + dx
                    if 0 <= ny < h and 0 <= nx < w and alpha[ny, nx] and not visited[ny, nx]:
                        visited[ny, nx] = True
                        stack.append((ny, nx))
            if len(xs) >= min_pixels:
                blobs.append((min(xs), min(ys), max(xs) + 1, max(ys) + 1))
    return blobs


def _pick_animation_blobs(
    blobs: list[tuple[int, int, int, int]],
    frame_count: int,
) -> list[tuple[int, int, int, int]]:
    if not blobs:
        return []
    if len(blobs) <= frame_count:
        return sorted(blobs, key=lambda b: ((b[1] + b[3]) * 0.5, (b[0] + b[2]) * 0.5))

    centers = [((b[0] + b[2]) * 0.5, (b[1] + b[3]) * 0.5) for b in blobs]
    avg_h = float(np.median([b[3] - b[1] for b in blobs]))
    row_tol = max(12, int(avg_h * 0.55))

    indexed = list(enumerate(blobs))
    indexed.sort(key=lambda item: centers[item[0]][1])
    rows: list[list[int]] = []
    current = [indexed[0][0]]
    current_y = centers[indexed[0][0]][1]
    for idx, _blob in indexed[1:]:
        cy = centers[idx][1]
        if abs(cy - current_y) <= row_tol:
            current.append(idx)
        else:
            rows.append(current)
            current = [idx]
            current_y = cy
    rows.append(current)

    best_row = max(rows, key=len)
    best_row.sort(key=lambda idx: centers[idx][0])

    if len(best_row) == frame_count:
        return [blobs[idx] for idx in best_row]

    if len(best_row) > frame_count:
        picks: list[int] = []
        for i in range(frame_count):
            t = 0.0 if frame_count == 1 else float(i) / float(frame_count - 1)
            picks.append(best_row[int(round(t * (len(best_row) - 1)))])
        return [blobs[idx] for idx in picks]

    return [blobs[idx] for idx in best_row]


def _cluster_row_bands(alpha: np.ndarray) -> list[tuple[int, int]]:
    row_sums = alpha.sum(axis=1)
    if row_sums.max() == 0:
        return [(0, alpha.shape[0])]
    threshold = max(3, int(row_sums.max() * 0.12))
    active = np.where(row_sums >= threshold)[0]
    if active.size == 0:
        return [(0, alpha.shape[0])]

    bands: list[tuple[int, int]] = []
    start = int(active[0])
    prev = int(active[0])
    gap_limit = max(4, int(alpha.shape[0] * 0.04))
    for row in active[1:]:
        row = int(row)
        if row - prev > gap_limit:
            bands.append((max(0, start - 1), min(alpha.shape[0], prev + 2)))
            start = row
        prev = row
    bands.append((max(0, start - 1), min(alpha.shape[0], prev + 2)))
    return bands


def _split_columns_in_band(
    alpha_band: np.ndarray,
    band_top: int,
    frame_count: int,
) -> list[tuple[int, int, int, int]]:
    col_sums = alpha_band.sum(axis=0).astype(np.float32)
    if col_sums.max() <= 0:
        return []

    smooth = np.convolve(col_sums, np.ones(5) / 5.0, mode="same")
    threshold = max(2.0, float(smooth.max()) * 0.08)
    active = smooth >= threshold

    segments: list[tuple[int, int]] = []
    start = None
    for x, on in enumerate(active):
        if on and start is None:
            start = x
        elif not on and start is not None:
            segments.append((start, x))
            start = None
    if start is not None:
        segments.append((start, len(active)))

    if len(segments) <= 1:
        width = max(1, alpha_band.shape[1] // max(frame_count, 1))
        segments = [(i * width, min((i + 1) * width, alpha_band.shape[1])) for i in range(frame_count)]

    if len(segments) > frame_count:
        scored = sorted(
            segments,
            key=lambda seg: float(col_sums[seg[0] : seg[1]].sum()),
            reverse=True,
        )
        segments = sorted(scored[:frame_count], key=lambda seg: seg[0])
    elif len(segments) < frame_count and segments:
        while len(segments) < frame_count:
            widest_idx = max(range(len(segments)), key=lambda i: segments[i][1] - segments[i][0])
            left, right = segments[widest_idx]
            mid = (left + right) // 2
            segments[widest_idx] = (left, mid)
            segments.insert(widest_idx + 1, (mid, right))

    bottom = band_top + alpha_band.shape[0]
    boxes: list[tuple[int, int, int, int]] = []
    for left, right in segments[:frame_count]:
        slice_alpha = alpha_band[:, left:right]
        ys, xs = np.where(slice_alpha)
        if len(xs) == 0:
            boxes.append((left, band_top, right, bottom))
            continue
        boxes.append((
            left + int(xs.min()),
            band_top + int(ys.min()),
            left + int(xs.max()) + 1,
            band_top + int(ys.max()) + 1,
        ))
    return boxes


def _split_columns_by_projection(alpha: np.ndarray, frame_count: int) -> list[tuple[int, int, int, int]]:
    bands = _cluster_row_bands(alpha)
    best_boxes: list[tuple[int, int, int, int]] = []
    best_score = -1
    for top, bottom in bands:
        band = alpha[top:bottom, :]
        boxes = _split_columns_in_band(band, top, frame_count)
        score = len(boxes) * 1000 + int(band.sum())
        if score > best_score:
            best_score = score
            best_boxes = boxes
    return best_boxes


def split_sprite_sheet(
    image: Image.Image,
    columns: int,
    rows: int,
    frame_size: tuple[int, int],
) -> Image.Image:
    """Extract animation frames from a sheet and rebuild a clean horizontal strip."""
    fw, fh = frame_size
    keyed = image.convert("RGBA")
    frame_count = columns * rows
    arr = np.array(keyed)
    alpha = arr[:, :, 3] > 32

    boxes = _split_columns_by_projection(alpha, frame_count)
    frames: list[Image.Image] = []

    if len(boxes) >= max(2, frame_count // 2):
        for box in boxes[:frame_count]:
            cell = keyed.crop(box)
            trimmed = trim_transparent(cell, pad=1)
            if trimmed.width <= 0 or trimmed.height <= 0:
                trimmed = Image.new("RGBA", (fw, fh), (0, 0, 0, 0))
            else:
                trimmed = _fit_frame(trimmed, fw, fh)
            frames.append(trimmed)
    else:
        blobs = _find_sprite_blobs(keyed)
        picked = _pick_animation_blobs(blobs, frame_count)
        for box in picked[:frame_count]:
            cell = keyed.crop(box)
            trimmed = trim_transparent(cell, pad=1)
            if trimmed.width <= 0 or trimmed.height <= 0:
                trimmed = Image.new("RGBA", (fw, fh), (0, 0, 0, 0))
            else:
                trimmed = _fit_frame(trimmed, fw, fh)
            frames.append(trimmed)

    while len(frames) < frame_count and frames:
        frames.append(frames[-1].copy())

    sheet = Image.new("RGBA", (fw * frame_count, fh), (0, 0, 0, 0))
    for idx, frame in enumerate(frames[:frame_count]):
        sheet.paste(frame, (idx * fw, 0))
    return sheet


def _fit_frame(image: Image.Image, fw: int, fh: int) -> Image.Image:
    """Scale sprite to fit inside frame while preserving aspect ratio."""
    scale = min(fw / image.width, fh / image.height)
    new_w = max(1, int(round(image.width * scale)))
    new_h = max(1, int(round(image.height * scale)))
    resized = image.resize((new_w, new_h), Image.Resampling.NEAREST)
    canvas = Image.new("RGBA", (fw, fh), (0, 0, 0, 0))
    offset = ((fw - new_w) // 2, (fh - new_h) // 2)
    canvas.paste(resized, offset)
    return canvas


def generate_sheet_image(api_key: str, spec: SheetSpec) -> Image.Image:
    prompt = f"{spec.style}. {spec.prompt}"
    payload = {
        "model": "agnes-image-2.0-flash",
        "prompt": prompt,
        "size": spec.size,
        "extra_body": {"response_format": "url"},
    }
    resp = requests.post(
        API_URL,
        headers={"Authorization": f"Bearer {api_key}", "Content-Type": "application/json"},
        json=payload,
        timeout=180,
    )
    if resp.status_code != 200:
        raise RuntimeError(f"{spec.name}: HTTP {resp.status_code} — {resp.text[:300]}")

    data = resp.json()
    item = data["data"][0]
    if "url" in item and item["url"]:
        img_resp = requests.get(item["url"], timeout=120)
        img_resp.raise_for_status()
        raw = Image.open(io.BytesIO(img_resp.content))
    elif "b64_json" in item and item["b64_json"]:
        raw = Image.open(io.BytesIO(base64.b64decode(item["b64_json"])))
    else:
        raise RuntimeError(f"{spec.name}: no image in response")

    raw = raw.convert("RGBA")
    RAW_DIR.mkdir(parents=True, exist_ok=True)
    raw.save(RAW_DIR / f"{spec.name}_raw.png")
    if spec.use_chroma:
        keyed = chroma_key_magenta(raw)
    else:
        keyed = raw
    return split_sprite_sheet(keyed, spec.columns, spec.rows, spec.frame_size)


def reprocess_sheet_from_raw(spec: SheetSpec) -> Path:
    raw_path = RAW_DIR / f"{spec.name}_raw.png"
    if not raw_path.exists():
        raise FileNotFoundError(f"missing raw file: {raw_path}")
    raw = Image.open(raw_path).convert("RGBA")
    keyed = chroma_key_magenta(raw) if spec.use_chroma else raw
    final = split_sprite_sheet(keyed, spec.columns, spec.rows, spec.frame_size)
    out_path = _sheet_out_path(spec)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    final.save(out_path, "PNG")
    print(
        f"reprocessed sheet {out_path} "
        f"({spec.columns}x{spec.rows} @ {spec.frame_size[0]}x{spec.frame_size[1]})"
    )
    return out_path


def process_sheet(spec: SheetSpec, api_key: str, skip_existing: bool) -> Path:
    out_path = _sheet_out_path(spec)
    if skip_existing and out_path.exists():
        print(f"skip {out_path.name} (exists)")
        return out_path
    print(f"generating sheet {spec.name} -> {out_path} ...")
    image = generate_sheet_image(api_key, spec)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    image.save(out_path, "PNG")
    print(
        f"  saved {out_path} "
        f"({spec.columns}x{spec.rows} frames, {spec.frame_size[0]}x{spec.frame_size[1]} each)"
    )
    return out_path


def generate_image(api_key: str, spec: AssetSpec) -> Image.Image:
    prompt = f"{spec.style}. {spec.prompt}"
    payload = {
        "model": "agnes-image-2.0-flash",
        "prompt": prompt,
        "size": spec.size,
        "extra_body": {"response_format": "url"},
    }
    resp = requests.post(
        API_URL,
        headers={"Authorization": f"Bearer {api_key}", "Content-Type": "application/json"},
        json=payload,
        timeout=180,
    )
    if resp.status_code != 200:
        raise RuntimeError(f"{spec.name}: HTTP {resp.status_code} — {resp.text[:300]}")

    data = resp.json()
    item = data["data"][0]
    if "url" in item and item["url"]:
        img_resp = requests.get(item["url"], timeout=120)
        img_resp.raise_for_status()
        raw = Image.open(io.BytesIO(img_resp.content))
    elif "b64_json" in item and item["b64_json"]:
        raw = Image.open(io.BytesIO(base64.b64decode(item["b64_json"])))
    else:
        raise RuntimeError(f"{spec.name}: no image in response")

    raw = raw.convert("RGBA")
    RAW_DIR.mkdir(parents=True, exist_ok=True)
    raw.save(RAW_DIR / f"{spec.name}_raw.png")
    if spec.use_chroma:
        keyed = chroma_key_magenta(raw)
        trimmed = trim_transparent(keyed)
        final = trimmed.resize(spec.target_size, Image.Resampling.NEAREST)
    else:
        final = raw.resize(spec.target_size, Image.Resampling.NEAREST)
    return final


def reprocess_from_raw(spec: AssetSpec) -> Path:
    raw_path = RAW_DIR / f"{spec.name}_raw.png"
    if not raw_path.exists():
        raise FileNotFoundError(f"missing raw file: {raw_path}")
    raw = Image.open(raw_path).convert("RGBA")
    if spec.use_chroma:
        keyed = chroma_key_magenta(raw)
        trimmed = trim_transparent(keyed)
        final = trimmed.resize(spec.target_size, Image.Resampling.NEAREST)
    else:
        final = raw.resize(spec.target_size, Image.Resampling.NEAREST)
    out_path = _out_path(spec)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    final.save(out_path, "PNG")
    print(f"reprocessed {out_path} ({spec.target_size[0]}x{spec.target_size[1]})")
    return out_path


def process_asset(spec: AssetSpec, api_key: str, skip_existing: bool) -> Path:
    out_path = _out_path(spec)
    if skip_existing and out_path.exists():
        print(f"skip {out_path.name} (exists)")
        return out_path
    print(f"generating {spec.name} -> {out_path} ...")
    image = generate_image(api_key, spec)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    image.save(out_path, "PNG")
    print(f"  saved {out_path} ({spec.target_size[0]}x{spec.target_size[1]})")
    return out_path


def main() -> None:
    parser = argparse.ArgumentParser(description="Generate Sheep Defense sprites via Agnes AI")
    parser.add_argument("--api-key", help="Agnes API key (default: env or Cursor settings)")
    parser.add_argument("--only", nargs="*", help="Asset names to generate (default: all)")
    parser.add_argument("--sprites", action="store_true", help="Generate game sprites only")
    parser.add_argument("--vfx", action="store_true", help="Generate VFX sprites only")
    parser.add_argument("--skip-existing", action="store_true", help="Skip if output PNG exists")
    parser.add_argument("--list", action="store_true", help="List asset names")
    parser.add_argument("--upgrades", action="store_true", help="Generate tower upgrade preview sprites only")
    parser.add_argument("--spec", action="store_true", help="Generate specialization tower sprites only")
    parser.add_argument("--sheets", action="store_true", help="Generate wolf animation sprite sheets only")
    parser.add_argument("--all", action="store_true", help="Generate all assets including wolf animation sheets")
    parser.add_argument("--reprocess", action="store_true", help="Re-chroma-key from _raw/ without API calls")
    parser.add_argument("--reprocess-sheets", action="store_true", help="Re-split wolf sheets from _raw/ without API")
    args = parser.parse_args()

    if args.list:
        for spec in ALL_ASSETS:
            sub = f"{spec.subdir}/" if spec.subdir else ""
            print(f"{spec.name:18} -> {sub}{spec.output} ({spec.target_size[0]}x{spec.target_size[1]})")
        for spec in WOLF_SHEET_ASSETS:
            sub = f"{spec.subdir}/" if spec.subdir else ""
            print(
                f"{spec.name:24} -> {sub}{spec.output} "
                f"({spec.columns}x{spec.rows} @ {spec.frame_size[0]}x{spec.frame_size[1]}) [sheet]"
            )
        return

    sheet_targets: list[SheetSpec] = []
    asset_targets: list[AssetSpec] = []

    if args.sheets and not args.all:
        sheet_targets = WOLF_SHEET_ASSETS
    elif args.all:
        asset_targets = ALL_ASSETS
        sheet_targets = WOLF_SHEET_ASSETS
    elif args.sprites and args.vfx:
        asset_targets = ALL_ASSETS
    elif args.upgrades:
        asset_targets = UPGRADE_ASSETS
    elif args.spec:
        asset_targets = SPEC_ASSETS
    elif args.vfx:
        asset_targets = VFX_ASSETS
    elif args.sprites:
        asset_targets = ASSETS
    else:
        asset_targets = ALL_ASSETS

    if args.only:
        names = set(args.only)
        sheet_targets = [s for s in WOLF_SHEET_ASSETS if s.name in names]
        asset_targets = [s for s in ALL_ASSETS if s.name in names]
        missing = names - {s.name for s in sheet_targets} - {s.name for s in asset_targets}
        if missing:
            raise SystemExit(f"Unknown assets: {', '.join(sorted(missing))}")

    if args.reprocess_sheets:
        for spec in sheet_targets or WOLF_SHEET_ASSETS:
            try:
                reprocess_sheet_from_raw(spec)
            except Exception as exc:
                print(f"ERROR {spec.name}: {exc}", file=sys.stderr)
        return

    if args.reprocess:
        for spec in asset_targets:
            try:
                reprocess_from_raw(spec)
            except Exception as exc:
                print(f"ERROR {spec.name}: {exc}", file=sys.stderr)
        return

    if not sheet_targets and not asset_targets:
        raise SystemExit("No targets selected")

    api_key = load_api_key(args.api_key) if sheet_targets else None
    ok, fail = 0, 0

    for i, spec in enumerate(sheet_targets):
        if i > 0:
            time.sleep(2)
        for attempt in range(3):
            try:
                if api_key is None:
                    api_key = load_api_key(args.api_key)
                process_sheet(spec, api_key, args.skip_existing)
                ok += 1
                break
            except Exception as exc:
                if attempt < 2:
                    print(f"retry {spec.name} ({attempt + 1}/3): {exc}")
                    time.sleep(5)
                else:
                    print(f"ERROR {spec.name}: {exc}", file=sys.stderr)
                    fail += 1

    if sheet_targets and asset_targets:
        api_key = load_api_key(args.api_key)

    for i, spec in enumerate(asset_targets):
        if i > 0:
            time.sleep(2)
        for attempt in range(3):
            try:
                if api_key is None:
                    api_key = load_api_key(args.api_key)
                process_asset(spec, api_key, args.skip_existing)
                ok += 1
                break
            except Exception as exc:
                if attempt < 2:
                    print(f"retry {spec.name} ({attempt + 1}/3): {exc}")
                    time.sleep(5)
                else:
                    print(f"ERROR {spec.name}: {exc}", file=sys.stderr)
                    fail += 1
    print(f"done: {ok} ok, {fail} failed")


if __name__ == "__main__":
    main()
