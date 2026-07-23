# Wave Events Expansion Implementation Plan

> **For agentic workers:** Execute task-by-task. Steps use checkbox (`- [ ]`) syntax. Do not auto-commit unless the user asks.

**Goal:** Expand wave events (15-wave campaign + endless random), per-event Agnes backgrounds/portals, and wave-scoped modifiers that clear after each wave (except SIEGE ruins).

**Architecture:** Config-driven `WaveEvents.Kind` → effect dictionary applied by `GameManager`; systems read flags from GameManager; `main.gd` swaps BG; new portal/rebuild nodes for PORTAL/SIEGE.

**Tech Stack:** Godot 4.6 GDScript, Agnes image API via `tools/generate_sprites.py`

## Global Constraints

- Campaign: 15 waves; Endless random events (~20% NONE)
- One event per wave; clear on wave end except permanent tower destroy
- Spawn total cap: 100
- Rebuild cost: 80% of original
- Relay on carrier death; portals 2–3 pairs; portal + event BGs via Agnes
- Answer UI in Chinese; do not commit unless asked

## File map

| File | Role |
|---|---|
| `scripts/systems/wave_events.gd` | Kind enum, names, pick, apply → effect dict |
| `scripts/autoload/GameManager.gd` | Flags, clear, campaign 15, portal lifecycle hooks |
| `scripts/autoload/Data.gd` | 15 WAVES, spawn cap, tower HP, rebuild rate |
| `scripts/systems/wolf_spawner.gd` | Enforce cap |
| `scripts/main.gd` | BG swap, portal spawn/clear, relocate input |
| `scripts/towers/tower_base.gd` | HP, movable drag, destroy → marker |
| `scripts/systems/rebuild_marker.gd` | Rebuild UI/pay |
| `scripts/systems/portal_pair.gd` | Bidirectional teleport |
| `scripts/enemies/wolf.gd` | Phase, wander, siege attack, relay, portal use, evasion helper |
| `scripts/towers/projectile.gd` / `cannonball.gd` / towers | Evasion rolls |
| `scripts/systems/wolf_pathfinding.gd` | Phase walkable towers |
| `tools/generate_sprites.py` | EVENT_BG_ASSETS + portal_gate |
| `scripts/ui/menu.gd` / `hud.gd` | 15-wave copy |

---

### Task 1: Event core + 15 waves + spawn cap

**Files:** `wave_events.gd`, `GameManager.gd`, `Data.gd`, `wolf_spawner.gd`, `menu.gd`

- [ ] Expand `WaveEvents.Kind` + `EVENT_NAMES` + `default_effect()` + `apply()` returning full flags + `bg_path`
- [ ] `pick_for_wave`: campaign table waves 1–15; endless weighted random
- [ ] GameManager: store flags, `clear_wave_modifiers()`, CAMPAIGN_WAVE_COUNT=15, call clear on wave complete before intermission
- [ ] Data.WAVES 15 entries; `get_wave_config` clamps total ≤ 100
- [ ] Menu: 「战役模式（15 波）」

**Verify:** Start campaign → HUD shows x/15; wave 2 label 冲锋; wave clear restores range_mult=1

---

### Task 2: Agnes backgrounds + portal sprite

**Files:** `tools/generate_sprites.py`, outputs under `assets/sprites/bg/` + `portal_gate.png`

- [ ] Add EVENT_BG_ASSETS (11 moods) + portal_gate AssetSpec
- [ ] Run generator for those names only
- [ ] Wire `bg_path` in WaveEvents to `res://assets/sprites/bg/bg_*.png`

**Verify:** Files exist on disk; Godot imports without error

---

### Task 3: Background swap

**Files:** `main.gd`, optionally `scenes/main.tscn`

- [ ] On `wave_event_changed` / modifiers: set GrassBg texture from effect `bg_path` or default grass
- [ ] On clear: restore grass_bg

**Verify:** Wave 2 visually changes ground; after clear returns

---

### Task 4: FOG / SHORT_RANGE / PHASE / RELOCATE

- [ ] FOG 0.85 / SHORT_RANGE 0.65 via range_mult (existing tower refresh)
- [ ] PHASE: GameManager flag → wolf collision_mask clears tower bit; pathfinder ignores towers; restore on clear
- [ ] RELOCATE: while flag, drag selected tower with placement validation; update pathfinder on drop

**Verify:** Fog shortens range indicator; phase wolves walk through towers; relocate drag works that wave only

---

### Task 5: EVASION / WANDER / RELAY

- [ ] `Wolf.try_evade()` used by projectile/cannonball/direct hits
- [ ] Wander: lateral jitter on seek path when flag; off while carrying
- [ ] Relay: in die path, if sheep_relay find nearest wolf in 200px and grab; else existing return

**Verify:** Evasion misses sometimes; wander paths wiggle; relay transfers sheep

---

### Task 6: PORTAL

- [ ] `portal_pair.gd` + spawn 2–3 pairs from anchors in main
- [ ] Wolf seeks portal when beneficial; 1.5s cooldown
- [ ] Clear portals on modifier clear

**Verify:** Wave 13 portals appear; wolves teleport; gone next wave

---

### Task 7: SIEGE + rebuild

- [ ] Tower HP from Data; wolves melee damage towers when flag
- [ ] Destroy → RebuildMarker with snapshot + 80% cost
- [ ] Click marker + pay → restore tower; marker freed

**Verify:** Siege damages towers; dead tower stays gone after wave; rebuild works

---

### Task 8: Smoke pass

- [ ] Campaign schedule matches spec table
- [ ] Endless rolls events
- [ ] Cap never exceeds 100
- [ ] HUD shows Chinese event labels

---

## Spec coverage check

| Spec item | Task |
|---|---|
| 15 waves + endless random | 1 |
| Effect flags + clear | 1 |
| Spawn ≤100 | 1 |
| Agnes BG + portal | 2 |
| BG swap | 3 |
| FOG/SHORT/PHASE/RELOCATE | 4 |
| EVASION/WANDER/RELAY | 5 |
| PORTAL | 6 |
| SIEGE + rebuild 80% | 7 |
| Menu/HUD | 1, 8 |
