# Sheep Defense — Game Concept Document

## Core Fantasy
Protect a single precious sheep from waves of wolves. Build towers as barriers and weapons. The sheep is irreplaceable — if it reaches the cave, the game is lost.

## Unique Hook
Towers have **physical collision** with wolves — they're both weapons AND walls. Positioning matters twice as much: DPS and path blocking.

## Target Aesthetics (MDA)
1. **Challenge** (primary) — mastery through tower placement and upgrade choices
2. **Fantasy** — pastoral defense, the lone shepherd against the wild
3. **Sensation** — satisfying arrow volleys and cannon impacts

## Game Pillars
1. **One life, one sheep** — the sheep is unique and irreplaceable. Every decision orbits its safety.
2. **Towers are obstacles** — collision matters. Build walls, not just guns.
3. **Meaningful upgrades** — two exclusive paths: attribute vs. element. No going back.
4. **Readable battlefield** — 2D clarity. Every wolf, tower, and projectile is instantly legible.

## What This Game Is NOT
- Not a maze builder — the fence pre-exists with fixed gaps
- Not a hero game — no controllable character, towers only
- Not endless — finite waves per level

## Core Mechanics

### Sheep
- Starts at the pen center (initial position)
- Pen is surrounded by fence with 2-4 gaps
- If grabbed by wolf: carried toward cave
- If wolf carrying sheep is killed: sheep returns to initial position
- If wolf reaches cave with sheep: **wolf wins (game over)**

### Wolves
- Spawn from cave(s) on map edge
- Navigate toward sheep pen
- Can pass through fence gaps only
- Towers block wolves (collision) — wolves must path around them
- Grab sheep on contact, then return to cave
- Types: Scout (fast/weak), Warrior (medium), Tank (slow/tough)

### Towers

#### Arrow Tower (Basic)
- Fast attack speed, single target
- Low damage, long range
- Upgrade paths:
  - **Attribute**: Increased damage, range, attack speed
  - **Element**: Fire arrows (DoT), Ice arrows (slow), Lightning (chain)

#### Cannon Tower (Basic)
- Slow attack speed, AoE splash
- High damage, medium range
- Upgrade paths:
  - **Attribute**: Increased damage, splash radius, attack speed
  - **Element**: Explosive (bigger AoE), Poison (DoT cloud), Shock (stun)

### Targeting
- **Default**: Nearest wolf (by distance to tower)
- **Marked**: Shift+Click on a wolf to mark it — all towers prioritize it
- Marked wolf shows a visible indicator

### Fence
- Pre-placed barrier around sheep pen
- Has fixed gaps (2-4 depending on map)
- Indestructible
- Wolves can only pass through gaps

### Cave
- Wolf spawn point
- Wolves emerge in waves
- Also the wolf's "goal" — carrying sheep back here = wolf wins

## Upgrade System

### Evolution Tree (Arrow / Cannon / Shock)

All buildable towers start as **base only**. Advanced forms come from upgrades:

1. **Tier 1 (permanent):** Attack Speed / Range / Damage → tower **type changes**
2. **Tier 2:** add an **element** OR **morph attack**
   - Arrow → Thorn / Catapult (+ Fire/Ice/Lightning)
   - Cannon → Grenade / Gas (+ Explosive/Poison/Shock)
   - Shock → Chain / Stasis (+ Stun/Slow/Burn)
3. **Tier 3 (apex):** glam ammo + higher damage, or add element to morph then apex

## Wave System
- Waves increase in wolf count and type diversity
- Between waves: preparation time (place/upgrade towers)
- Wolf types per wave:
  - 1-3: Scouts only
  - 4-6: Scouts + Warriors
  - 7-10: All types
  - 10+: Boss wolves (very tough)

## Economy
- Gold earned: killing wolves
- Gold spent: placing towers, upgrading towers
- No selling towers (placement is permanent — reinforces the "wall" role)

## Win/Lose Conditions
- **Win**: Survive all waves (all wolves dead)
- **Lose**: Wolf carries sheep into cave
