# Ranch UI + CC Balance Implementation Plan

> **For agentic workers:** Implement task-by-task. Checkboxes track progress.

**Goal:** Lower freeze chance, make paralysis probabilistic (higher chance, shorter than freeze), and apply wood-ranch Theme UI.

**Architecture:** Data-driven CC numbers; stun_chance wired through cannon/shock; RanchTheme autoload + optional Agnes UI sprites.

**Tech Stack:** Godot 4.6 GDScript, Agnes via `tools/generate_sprites.py`

## Global Constraints

- Freeze chance 0.12 / duration 1.0; paralysis chance 0.28 / duration 0.45; apex caps 0.15 / 0.35.
- UI pastoral wood; Chinese-capable fonts; no API keys in repo.

---

### Task 1: CC data + wiring

- [ ] Update `Data.gd` ice + shock/stun fields and copy
- [ ] `cannonball.gd` / `cannon_tower.gd` chance stun
- [ ] `shock_tower.gd` chance stun
- [ ] Cap apex chances in apply paths

### Task 2: RanchTheme + apply

- [ ] Add `scripts/autoload/RanchTheme.gd` + project.godot autoload
- [ ] Apply theme in `menu.gd` / `hud.gd`
- [ ] Soften overlay colors to match ranch palette

### Task 3: Agnes UI sprites

- [ ] Add `UI_ASSETS` to `generate_sprites.py`
- [ ] Generate panel + buttons into `assets/sprites/ui/`
- [ ] Theme prefers textures when present

### Task 4: Smoke

- [ ] Headless project load / quick play sanity
