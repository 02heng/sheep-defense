# Cannonball Visibility & VFX Polish — Design Spec

**Date:** 2026-07-24  
**Status:** Implemented  
**Project:** Sheep Defense (Godot 4 / GDScript)

## Goal

Make cannon projectiles easy to see in combat: larger ball sprites, visible in-flight trails, and bigger impact blasts — without changing damage/CC numbers.

## Decisions (locked)

| Topic | Choice |
|---|---|
| Scope | Visual only (scale + VFX); no balance changes |
| Approach | Reuse existing VFX pipeline (no new Agnes assets required) |
| Coverage | All cannon-line balls (base / grenade / gas / elemental), including shared `cannonball.gd` users (e.g. catapult rock) |
| Trail style | Periodic trail spawn like arrows (`projectile.gd`), element-tinted when applicable |

## Current problems

- `cannon_tower.gd` scales balls to ~0.55–0.85 — hard to spot on the meadow
- `cannonball.gd` has **no flight trail** (arrows already trail via `VFXManager`)
- Impact spawn uses `splash_radius / 60.0` then `VFXManager.GLOBAL_SCALE` (0.45) — explosions read too small
- Collision radius is 6px — undersized relative to a bigger sprite

## Design

### 1. Larger projectile sprite

In `cannon_tower.gd` `_create_cannonball()` (and keep catapult rock creation consistent if it sets its own scale):

| Variant | Target sprite scale (approx.) |
|---|---|
| Default | 1.20 |
| Speed path | 1.05 |
| Damage / heavy | 1.35 |
| Grenade | 1.30 |
| Gas | 1.25 |
| Apex | ×1.20 on top of above |

Collision `CircleShape2D.radius`: **6 → 11** (default); heavy/grenade may use **12–13**.

### 2. In-flight trail

Extend `cannonball.gd`:

- `_trail_timer` (~0.05s interval)
- Default trail: reuse `catapult_dust` or a smoke-tinted burst / `arrow_trail` scaled up slightly for “cannon smoke”
- Element mapping:
  - `explosive` → small `fire_hit` / warm trail
  - `poison` → small `poison_cloud` tint trail
  - `shock` → small `shock` / lightning speck trail
- Trail scale ~0.35–0.55 (under ball size), `z_index` below or at projectile layer
- Optional: set `_trail_vfx` / `_effect_type` from tower when creating the ball (same pattern as arrow `_effect_type`)

### 3. Bigger impact + muzzle

- Impact: multiply current spawn scale by **~1.8**, with a **minimum** so tiny splash radii still pop (e.g. `max(splash/60 * 1.8, 1.4)` before `GLOBAL_SCALE` — tune in implementation)
- Keep element-specific impact types (`explosion` / `poison_cloud` / `shock`) unchanged; only size
- Cannon `muzzle_flash` scale: raise from ~0.85 → **~1.15** (apex ~1.35)

### 4. Out of scope

- New Agnes sprites for trails
- Damage, splash radius gameplay values, stun/poison numbers
- Arrow / shock tower VFX (except shared `VFXManager` helpers if a tiny reusable trail helper is added)

## Files likely touched

- `scripts/towers/cannon_tower.gd` — sprite scale, collision, trail type wiring, muzzle scale
- `scripts/towers/cannonball.gd` — trail loop, impact scale boost
- `scripts/towers/arrow_tower.gd` — only if catapult rock scale needs the same bump
- `scripts/systems/vfx_manager.gd` — optional `cannon_trail` alias mapping to existing FX (if cleaner than reusing names)

## Success criteria

1. At 1280×720, a flying cannonball is clearly visible against grass without pausing
2. Trail is continuous enough to read trajectory (not a single speck)
3. Impact flash/blast is obviously larger than today’s
4. No new script errors under Godot MCP / headless play
5. Combat numbers unchanged (gold, HP dealt, splash radius gameplay value)

## Risks

- Too-large trails may clutter with many cannons → keep trail interval ≥0.05s and trail scale modest
- Bigger collision may feel “sticky” hits earlier — acceptable for readability; do not enlarge splash **gameplay** radius
