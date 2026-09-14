# Combat / Economy / Wave Overhaul Implementation Plan

> **For agentic workers:** Implement task-by-task. Steps use checkbox syntax.

**Goal:** Land poison/burn/lightning status rules, colored damage numbers, economy retune, and timed wave rhythm C.

**Architecture:** Centralize status on `Wolf`; route damage styles through `DamageNumber`; retune `Data` + `GameManager` wave clock.

**Tech Stack:** Godot 4.6 GDScript

## Global Constraints

- Poison: 10% current HP
- Burn execute: 15% missing HP; burn DoT fixed/sec
- Lightning stun at 15 stacks
- Start gold 200; build 15/30/25; upgrades 100/160/240
- Wave interval 10→3s auto-spawn without requiring clear

---

### Task 1: Data + economy
- [ ] Update tower costs, upgrade tiers, wolf gold, STARTING_GOLD, damage uplift helpers

### Task 2: DamageNumber styles
- [ ] Support style enum/string including execute red/blue

### Task 3: Wolf statuses
- [ ] poison_pct hit, burn execute+DoT, lightning stacks→stun; take_damage(amount, style)

### Task 4: Wire towers/projectiles
- [ ] Fire/poison/lightning paths use new APIs; remove random electric stun chance

### Task 5: Wave clock C + HUD
- [ ] Independent spawn timer; stipend formula; countdown label
