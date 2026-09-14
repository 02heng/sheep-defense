# Tower Spec Path (专精强化) — Design Spec

**Date:** 2026-07-24  
**Status:** Implemented  
**Project:** Sheep Defense

## Goal

After T0 stat branching (速射/重箭/长弓等), offer a **专精强化** path at T1 that locks the tower into **panel-only** upgrades (attack + attack speed). No elements, morphs, or apex enchantments. Each of 5 levels has unique Agnes art.

## Flow

```
T0 base → T1 pick stat form → T2 choices:
  - morph / element (existing)
  - 专精强化 I  ← locks path
      → 专精 II → III → IV → V (panel only)
```

## Rules

| Rule | Detail |
|---|---|
| Lock | `spec_level >= 1` → evolution menu only offers next spec (or empty at V) |
| Forbidden | element / morph / apex while `spec_level > 0` |
| Bonus / level | `damage *= 1.18`, `attack_speed *= 1.12` (cumulative via `pow`) |
| Costs | `[320, 440, 560, 700, 860]` for levels I–V |
| Cap | `SPEC_MAX_LEVEL = 5` |
| Art | `tower_{arrow\|cannon\|shock}_spec_{1..5}.png` (15 total) |

## Data / code

- Constants & resolve: `scripts/autoload/Data.gd`
- Tower state: `spec_level` on `scripts/towers/tower_base.gd`
- Rebuild snapshot includes `spec_level` (`scripts/main.gd`)
- Agnes specs: `SPEC_ASSETS` in `tools/generate_sprites.py` (`--spec`)

## Art direction

Craftsmanship-only progression (gold trim, thicker beams / barrels / coils). **No** fire/ice/lightning/poison/frost coloring.
