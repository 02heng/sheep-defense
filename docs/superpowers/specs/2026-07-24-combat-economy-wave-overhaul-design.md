# Combat / Economy / Wave Rhythm Overhaul — Design Spec

**Date:** 2026-07-24  
**Status:** Approved (user tweaks applied)  
**Project:** Sheep Defense

## Locked decisions

| Topic | Choice |
|---|---|
| Wave rhythm | Timed auto-spawn (mode C): do not fully wait for clear |
| Inter-wave interval | Start 10s, decrease with wave number, floor 3s; countdown ends → spawn next wave |
| Poison | **10% of current HP** per poison hit/tick |
| Burn execute | **15% of missing HP** as execute damage (fire/burn only) |
| Burn DoT | Status on wolf: fixed HP/sec; duration grows with tower upgrades |
| Lightning stun | Stack electric hits; stun only at **15** stacks, then reset |
| Damage numbers | Untyped white; element-colored; execute red+blue outline “斩” style |
| Build cost | Further reduced vs original |
| Upgrade cost | Proposed tier costs **doubled again** |
| Starting gold | **200** |
| Kill gold | ~×0.6 of current yields |
| Wave clear gold | Fixed `40 + wave×3` (replace % of held gold stipend) |
| Damage panels | CC elements lower uplift; non-CC higher uplift |

## Economy numbers (final)

| Item | Value |
|---|---|
| Starting gold | 200 |
| Arrow / Cannon / Shock build | **15 / 30 / 25** |
| Tier1 / Tier2 / Tier3 upgrade | **100 / 160 / 240** |
| Attribute upgrade (legacy) | 60 |
| Wolf gold_yield | scout 6, warrior 12, tank 21, boss 60 |
| Wave stipend | `40 + current_wave * 3` on wave clear (still awarded when a wave is cleared; timed next wave may already be running) |

## Damage uplift (on element / morph apply)

Relative to base tower damage when taking that branch:

- **CC** (ice, stun/shock paralysis, slow): ×1.20  
- **Non-CC** (fire/burn, poison, explosive, pure damage stats): ×1.45  
- Apex extra: ×1.15 on top of the above where already applied

## Status details

### Poison
- On poison hit or poison cloud tick: `damage = max(1, floor(current_hp * 0.10))`
- Damage number style: `poison` (green)

### Burn
- On fire/burn hit: apply execute `missing_hp * 0.15` (style `execute`) **and** apply/refresh burn DoT
- Burn DoT: `4` HP/sec base (+1 per upgrade tier of source if available), duration base `3s` + `1.5s * tier` (cap ~9s)
- Direct fire hit numbers: `fire`; execute numbers: `execute`

### Lightning paralysis
- Each lightning/shock electric hit adds 1 stack (cap display 15)
- At 15 stacks: stun `0.45s` (apex ×1.3), clear stacks
- Remove per-hit random stun chance for electric; stacks are the only path (ice freeze chance unchanged)

## Wave rhythm (mode C)

- Maintain a **wave spawn clock** independent of full clear
- Interval: `max(3.0, 10.0 - (wave-1) * 0.35)` seconds between auto starts (tune in code)
- When clock hits 0: `start_next_wave()` even if previous wolves still alive
- HUD shows countdown to next wave during combat
- Early-start button can still skip remaining wait for a small bonus (optional keep)

## Damage number API

```
DamageNumber.spawn(parent, pos, amount, style)
# style: "normal" | "fire" | "ice" | "lightning" | "poison" | "execute" | "critical"
```

Execute: larger font, red fill, blue outline/shadow; optional “斩” prefix for execute ≥ threshold or always for execute style.

## Files

- `scripts/autoload/Data.gd`, `GameManager.gd`
- `scripts/enemies/wolf.gd` (statuses + take_damage styles)
- `scripts/ui/damage_number.gd`
- `scripts/towers/*` (apply poison/burn/lightning rules)
- `scripts/ui/hud.gd` (next-wave countdown)

## Success

1. Poison ticks show green % current-HP damage  
2. Fire shows execute red/blue numbers ≈ 15% missing  
3. Lightning needs 15 hits to stun  
4. Waves auto-start on shrinking timer (10→3) without requiring clear  
5. Economy: cheap build, expensive upgrades, start 200, leaner kills, richer wave stipend  
