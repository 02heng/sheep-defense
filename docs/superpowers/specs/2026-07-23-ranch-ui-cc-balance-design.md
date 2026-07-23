# Ranch UI + CC Balance Design

**Date:** 2026-07-23  
**Status:** Approved

## Goals

1. Rebalance freeze vs paralysis (麻痹): freeze rarer; paralysis chance-based, shorter, more frequent than freeze.
2. Restyle menus/HUD panels/buttons/labels to a warm **wood ranch / pastoral** look (Agnes textures + Theme).

## Balance

| Effect | Chance | Duration | Miss behavior |
|--------|--------|----------|---------------|
| Freeze (ice) | **12%** (was 25%) | **1.0s** | Slow as today |
| Paralysis (cannon shock / shock stun) | **28%** | **0.45s** | Damage only |

Apex multipliers keep existing pattern but **cap** freeze ≤15%, paralysis ≤35%. Paralysis duration with apex must stay **below** base freeze duration.

Descriptions in Data updated to mention chance.

## UI (Approach B)

- Visual: warm wood panels, parchment text color `#2C1810`, grass accent `#5A8F3C`, gold `#D4A017`.
- Agnes assets under `assets/sprites/ui/`: panel, primary button, secondary button (opaque wood, no chroma).
- `RanchTheme` autoload builds a `Theme` (StyleBoxTexture when art exists, StyleBoxFlat fallback).
- Chinese-capable `SystemFont` (YaHei / Noto Sans SC fallbacks).
- Apply on Menu + HUD roots (and dynamic buttons inherit theme).

## Out of scope

- Tower aim rotation / fire recoil (separate request).
- Reworking combat sprite art.
