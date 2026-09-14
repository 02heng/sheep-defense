# Cannonball VFX Polish Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make cannonballs clearly visible with larger sprites, in-flight trails, and bigger impact VFX without changing combat numbers.

**Architecture:** Reuse `VFXManager` effects; wire trail type from tower creation into `cannonball.gd` (same pattern as `projectile.gd` trails). Scale sprites/collision in `_create_cannonball()` / catapult rock helper.

**Tech Stack:** Godot 4.6 GDScript, existing `VFXManager`

## Global Constraints

- Visual only — do not change damage, splash_radius gameplay value, stun/poison numbers
- No new Agnes assets required
- Trail interval ≥ 0.05s; trail scale modest to avoid clutter

---

## File map

| File | Role |
|---|---|
| `scripts/towers/cannonball.gd` | Trail loop + impact scale boost |
| `scripts/towers/cannon_tower.gd` | Sprite/collision scale, muzzle size, set trail type |
| `scripts/towers/arrow_tower.gd` | Catapult rock scale bump (shared script) |
| `scripts/systems/vfx_manager.gd` | Optional `cannon_trail` alias → `catapult_dust` |

---

### Task 1: Larger ball + muzzle + collision

**Files:** `cannon_tower.gd`, `arrow_tower.gd`

- [ ] Raise sprite scales per spec (default 1.20, speed 1.05, heavy 1.35, grenade 1.30, gas 1.25, apex ×1.2)
- [ ] Collision radius 11 (12–13 heavy/grenade)
- [ ] Muzzle flash 1.15 / apex 1.35
- [ ] Catapult rock scale ≈ 1.15–1.25

### Task 2: Flight trail + bigger impact

**Files:** `cannonball.gd`, `cannon_tower.gd`, optionally `vfx_manager.gd`

- [ ] Add `_trail_timer`, `_trail_vfx`, `_trail_scale` on cannonball
- [ ] Spawn trail every 0.05s in `_physics_process`
- [ ] Wire trail from tower: default `cannon_trail`/`catapult_dust`; explosive→`fire_hit`; poison→`poison_cloud`; shock→`shock` (small scale)
- [ ] Impact: `maxf(splash_radius / 60.0 * 1.8, 1.4)`
- [ ] Add `cannon_trail` match arm aliasing to catapult dust if useful

### Task 3: Verify

- [ ] Headless or MCP play: no script errors; visually larger ball/trail/blast
