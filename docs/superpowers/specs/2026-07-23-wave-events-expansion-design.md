# Wave Events Expansion — Design Spec

**Date:** 2026-07-23  
**Status:** Draft for review  
**Project:** Sheep Defense (Godot 4 / GDScript)

## Goal

Expand wave events so each special wave changes rules for that wave only (then restores defaults), pairs each event with a unique Agnes-generated background, and adds portal sprites via API. Campaign grows to ~15 waves; Endless keeps scaling and randomly picks events. Total wolves per wave cap at 100.

## Decisions (locked)

| Topic | Choice |
|---|---|
| Campaign length | ~15 waves |
| Endless | Continue after 15; each wave randomly picks one event (including occasional NONE) |
| Event concurrency | At most one event per wave |
| Event lifetime | Apply on wave start; clear on wave end (except permanent tower destruction from SIEGE) |
| Attackable towers | Permanent destroy; rebuild costs gold |
| Sheep pass | Relay: on carrier death, sheep instantly transfers to nearest other living wolf (else returns to pen) |
| Portals | 2–3 pairs per PORTAL wave; wolves use nearest useful portal; portal art via Agnes API |
| Backgrounds | One Agnes BG per non-NONE event; NONE / intermission uses default `grass_bg` |
| Rebuild pricing | 80% of original placement cost (tunable constant) |

## Architecture (Approach A — config-driven flags)

Extend `WaveEvents` with more `Kind` values and an `Effect` dictionary applied by `GameManager`:

```gdscript
# Conceptual shape
{
  "kind": Kind.PORTAL,
  "label": "...",
  "range_mult": 1.0,
  "spawn_interval_mult": 1.0,
  "towers_movable": false,
  "wolves_phase_towers": false,   # ignore tower collision
  "towers_attackable": false,
  "wolf_evasion_chance": 0.0,
  "wolf_wander": false,
  "sheep_relay": false,
  "spawn_portals": 0,             # pair count 0 / 2 / 3
  "bg_path": "res://assets/sprites/bg/bg_portal.png",
}
```

- `GameManager` stores active effect flags; systems read from GameManager (or a thin `WaveModifiers` helper).
- On wave complete / next wave prep: reset flags, despawn portals, restore collisions & range; do **not** respawn SIEGE-destroyed towers.
- Background: `main.gd` (or dedicated node) listens to `wave_event_changed` / new `wave_modifiers_changed` and swaps `GrassBg` / `EventBg` texture.

## Event catalog

| Kind | Player-facing label (CN) | Effects | Background mood |
|---|---|---|---|
| NONE | (empty) | Defaults | Default grass |
| RUSH | 冲锋！出怪加快 | `spawn_interval_mult` ≈ 0.5 | Urgent red-tinged field |
| ALPHA | 精英狼来袭！ | Force/boost elite/boss in spawn list | Dark ominous meadow |
| FOG | 雾夜：射程缩短 | `range_mult` ≈ 0.85 | Foggy muted grass |
| RELOCATE | 阵地调整：可移动炮塔 | `towers_movable` = true | Survey / blueprint-tinted field |
| PHASE | 虚影：狼可穿塔 | `wolves_phase_towers` = true | Ghostly translucent ground |
| SHORT_RANGE | 压制：射程大幅缩短 | `range_mult` ≈ 0.65 | Tight / compressed arena look |
| SIEGE | 攻城：狼攻击炮塔 | `towers_attackable` = true; wolves damage nearest tower in melee; HP=0 → unregister + free + leave rebuild marker | Scorched battlefield |
| EVASION | 灵巧：狼概率躲弹 | `wolf_evasion_chance` ≈ 0.25 | Darting / motion-blur grass |
| WANDER | 游荡：不走最短路 | `wolf_wander` = true; pathfinding adds lateral noise / bias | Winding trail meadow |
| RELAY | 接力：羊会传递 | `sheep_relay` = true | Linked / chain motif field |
| PORTAL | 传送门：择近跃迁 | Spawn 2–3 portal pairs; wolves teleport when beneficial | Rift / portal-scarred field |

Existing RUSH / ALPHA / FOG behavior remains; FOG and SHORT_RANGE both shrink range at different strengths (not stacked — only one event active).

## Campaign schedule (15 waves)

| Wave | Event |
|---|---|
| 1 | NONE |
| 2 | RUSH |
| 3 | NONE |
| 4 | FOG |
| 5 | RELOCATE |
| 6 | ALPHA |
| 7 | PHASE |
| 8 | NONE |
| 9 | EVASION |
| 10 | WANDER |
| 11 | SHORT_RANGE |
| 12 | RELAY |
| 13 | PORTAL |
| 14 | SIEGE |
| 15 | ALPHA (high spawn count from table) |

Menu copy: 「战役模式（15 波）」.

## Endless rules

- After campaign win, or when starting Endless from menu: waves continue with `get_wave_config(wave)` scaling.
- Event pick: random from full Kind pool weighted toward specials, with ~20% NONE for breathing room.
- Spawn total still capped at 100.

## Spawn scaling

- Expand `Data.WAVES` to 15 entries (or generate bases for waves 11–15).
- After building spawn list: `total = min(100, total)`.
- If over cap: trim from the end of the shuffled type list (or proportionally reduce counts) until ≤ 100.
- Endless cycle multiplier (existing) still applies before the cap.
- Approximate campaign totals: W1 ≈ 6 … W15 ≈ 55–70 before feel-tuning; Endless approaches 100.

## Mechanic details

### RELOCATE
- During combat (or whole wave including prep — prefer **combat + prep of that wave**): player can drag placed towers to valid empty cells / positions.
- Towers remain StaticBody2D obstacles while moving ends; snap to valid placement rules already used by build system.
- Clear flag when wave ends.

### PHASE
- Wolves ignore tower collision layers (fence still blocks unless design says otherwise — **fence still blocks**).
- Pathfinder treats tower cells as walkable for that wave only.
- Restore collision masks and dirty pathfinder on clear.

### SIEGE
- Wolves in range of a tower may enter an attack state: deal DPS to tower HP.
- Tower HP derived from tier/type (simple table in Data).
- On destroy: permanent remove; drop `RebuildMarker` at position with cost = `ceil(original_cost * 0.8)`.
- Paying rebuild instantiates same tower type/element/tier state if stored on marker; if too heavy, rebuild as **base tower of same line** at 80% base cost (prefer storing snapshot for fairness).

### EVASION
- On projectile / direct hit apply: if `randf() < evasion_chance`, skip damage (optional small miss VFX).
- AoE splash: each wolf rolls independently.

### WANDER
- While seeking sheep: add periodic lateral offset or pick waypoints with Y jitter so path is not shortest A*.
- When carrying sheep: still head to cave (can keep slight wander or disable — **disable wander while carrying** for readability).

### RELAY
- On carrier death: find nearest living non-dead wolf within radius R (e.g. 200px); if found, `grab_sheep` / attach; else sheep returns to pen as today.
- Only while event active.

### PORTAL
- Spawn 2 or 3 pairs at fixed-ish map slots (predefined anchors with jitter) so pairs don’t overlap sheep pen / cave unfairly.
- Each pair: entrance A ↔ exit B (bidirectional).
- Wolf uses portal if distance(wolf, entrance) + distance(exit, goal) < distance(wolf, goal) − margin.
- Short per-wolf cooldown after teleport (e.g. 1.5s).
- Despawn all portals on wave end.
- Art: Agnes-generated `portal_gate.png` (+ optional tinted duplicate for exit). Magenta chroma-key like other sprites.

## Art pipeline (Agnes)

Reuse `tools/generate_sprites.py`:

1. **Backgrounds** (`use_chroma: false`, large size, `assets/sprites/bg/`):
   - `bg_rush`, `bg_alpha`, `bg_fog`, `bg_relocate`, `bg_phase`, `bg_short_range`, `bg_siege`, `bg_evasion`, `bg_wander`, `bg_relay`, `bg_portal`
2. **Portal sprite** (`use_chroma: true`):
   - `portal_gate.png` — top-down magical stone/arc portal ring, pixel art, magenta key

Prompts stay pastoral fantasy + pixel art; each BG prompt encodes the event mood without cluttering gameplay readability (mostly ground texture, light props OK if sparse).

## Systems touch list

| Area | Files (expected) |
|---|---|
| Event enum / apply / clear | `scripts/systems/wave_events.gd` |
| Wave count, flags, signals | `scripts/autoload/GameManager.gd` |
| Wave table + costs + tower HP | `scripts/autoload/Data.gd` |
| Spawn cap | `scripts/systems/wolf_spawner.gd`, `Data.get_wave_config` |
| BG swap | `scripts/main.gd`, `scenes/main.tscn` |
| Move towers | `scripts/towers/tower_base.gd` (+ input/placement helper) |
| Phase collision / path | `wolf.gd`, `wolf_pathfinding.gd` |
| Siege combat / rebuild | `tower_base.gd`, new `rebuild_marker.gd`, wolf AI |
| Evasion | `projectile.gd`, `cannonball.gd`, direct-hit paths |
| Wander | `wolf.gd` / pathfinder |
| Relay | `wolf.gd` die / `sheep.gd` |
| Portals | new `portal_pair.gd` + scene |
| HUD labels | `hud.gd`, `menu.gd` |
| Assets | `tools/generate_sprites.py` |

## Non-goals

- Stacking multiple events on one wave
- Changing fence gap rules per event
- New game modes beyond Campaign / Endless
- Online / multiplayer

## Success criteria

1. Campaign is 15 waves; menu text matches.
2. Each scheduled event applies and fully clears (except SIEGE ruins).
3. Endless randomly rolls events; spawn never exceeds 100.
4. Each non-NONE event shows its Agnes background; portals use API art.
5. Relay / portal / phase / relocate / evasion / wander / siege behave as specified and are readable in HUD.

## Open tunables (post-ship balance)

- Exact `range_mult`, evasion %, tower HP, rebuild %, portal count 2 vs 3 weights
- Whether RELOCATE allows move during prep only vs whole wave
- SIEGE rebuild: full snapshot vs base-line only
