# Architecture Map — Sheep Defense

## File Layout
```
sheep-defense/
├── scenes/                 # Godot .tscn scene files
│   ├── main.tscn          # Root game scene
│   ├── towers/            # arrow_tower.tscn, cannon_tower.tscn
│   ├── enemies/           # wolf.tscn, sheep.tscn
│   ├── ui/                # hud.tscn
│   └── maps/              # map variants
├── scripts/               # GDScript source
│   ├── autoload/          # GameManager.gd, Data.gd
│   ├── towers/            # tower_base, arrow_tower, cannon_tower, projectile, cannonball
│   ├── enemies/           # wolf.gd, sheep.gd
│   ├── systems/           # wolf_spawner, fence, wolf_pathfinding
│   └── ui/                # hud.gd
├── assets/                # Sprites, audio, fonts
├── design/                # Game design docs
└── production/            # Sprints, milestones
```

## Autoloads
| Node | Purpose |
|------|---------|
| `GameManager` | Wave state, gold, marked wolf, sheep state, game phase |
| `Data` | All tower/wolf/wave config constants |

## Key Class Hierarchy
```
TowerBase (Node2D)
  → ArrowTower
  → CannonTower

Wolf (CharacterBody2D)

Projectile (Area2D)
Cannonball (Area2D)
```

## Signals Flow
```
GameManager
  → gold_changed    → HUD updates
  → wave_changed    → HUD + Spawner
  → phase_changed   → HUD + Main
  → wolf_marked     → All towers re-evaluate target
  → game_over       → HUD shows result
  → sheep_grabbed_update → visual feedback

TowerBase
  → turret_clicked  → HUD shows upgrade panel
```
