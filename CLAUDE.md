# Sheep Defense — 2D Tower Defense Game

Protect a single sheep from wolves using towers that double as physical barriers.

**Engine**: Godot 4.3+ | **Language**: GDScript | **Platform**: Desktop (Windows)

## Session Start Protocol

Load these files at startup:
1. `CLAUDE.md` (this file)
2. `design/game-concept.md` — game design document
3. `.claude/ARCHITECTURE_MAP.md` — codebase map
4. `.claude/COMMON_MISTAKES.md` — critical gotchas

## Quick Reference

- **Scripts**: `scripts/` — autoload, towers, enemies, ui, systems
- **Scenes**: `scenes/` — Godot .tscn files
- **Assets**: `assets/sprites/` — placeholder / final art
- **Design**: `design/` — GDD, balance sheets, mechanics specs

## Key Architecture Decisions

- Towers use Area2D for detection, StaticBody2D for collision
- Wolves use CharacterBody2D with A* pathfinding
- Fence is StaticBody2D with gaps (no collision at gap positions)
- Sheep is Area2D — detects wolf contact for grab
- GameManager autoload owns wave state, gold, game phase
- Data autoload stores all tower/wolf/wave configs as const dictionaries
