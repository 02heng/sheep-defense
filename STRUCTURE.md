# Sheep Defense — Architecture

## Dimension: 2D

## Autoloads

| Name | File | Purpose |
|------|------|---------|
| GameManager | res://scripts/autoload/GameManager.gd | Wave state, gold, phase, marked wolf, sheep grab tracking |
| Data | res://scripts/autoload/Data.gd | Tower/wolf/wave config dicts, constants |

## Input Actions

| Action | Keys |
|--------|------|
| LeftClick | Mouse Left Button |
| RightClick | Mouse Right Button |
| MarkWolf | Shift + Mouse Left Button |

## Scenes

### Main
- **File:** res://scenes/main.tscn
- **Root type:** Node2D
- **Script:** res://scripts/main.gd
- **Children:** Camera2D, Cave (Marker2D), WolfSpawner, WolfPathfinder, Sheep, Fence, Towers (container), UI (CanvasLayer)

### HUD
- **File:** res://scenes/ui/hud.tscn
- **Root type:** Control
- **Script:** res://scripts/ui/hud.gd
- **Children:** GoldLabel, WaveLabel, PhaseLabel, TowerPanel (ArrowBtn, CannonBtn), StartWaveBtn, UpgradePanel (TitleLabel, ButtonContainer), GameOverPanel (ResultLabel)

### Arrow Tower
- **File:** res://scenes/towers/arrow_tower.tscn
- **Root type:** Node2D
- **Script:** res://scripts/towers/arrow_tower.gd (extends TowerBase)
- **Children:** Sprite2D, DetectionArea, CollisionBody, ClickArea, AttackTimer

### Cannon Tower
- **File:** res://scenes/towers/cannon_tower.tscn
- **Root type:** Node2D
- **Script:** res://scripts/towers/cannon_tower.gd (extends TowerBase)
- **Children:** Sprite2D, DetectionArea, CollisionBody, ClickArea, AttackTimer

### Wolf
- **File:** res://scenes/enemies/wolf.tscn
- **Root type:** CharacterBody2D
- **Script:** res://scripts/enemies/wolf.gd
- **Children:** Sprite2D, CollisionShape2D, DetectionArea

## Scripts

### Main
- **File:** res://scripts/main.gd
- **Extends:** Node2D
- **Signals emitted:** (none)
- **Signals received:** GameManager.phase_changed, GameManager.wave_changed, GameManager.wolf_marked, HUD button presses

### GameManager (Autoload)
- **File:** res://scripts/autoload/GameManager.gd
- **Extends:** Node
- **Signals emitted:** gold_changed, wave_changed, phase_changed, wolf_marked, sheep_grabbed_update, game_over
- **State:** phase (PREP/COMBAT/GAME_OVER), gold, current_wave, marked_wolf, sheep, towers[], wolves[], sheep_grabbed, wolf_carrying_sheep

### Data (Autoload)
- **File:** res://scripts/autoload/Data.gd
- **Extends:** Node
- **Contains:** TOWERS dict, WOLVES dict, WAVES array, STARTING_GOLD, FENCE_COLOR, FENCE_THICKNESS

### Sheep
- **File:** res://scripts/enemies/sheep.gd
- **Extends:** Area2D
- **Group:** sheep
- **Key methods:** reset_position() — returns to initial pos, handles reparenting from wolf

### Wolf
- **File:** res://scripts/enemies/wolf.gd
- **Extends:** CharacterBody2D
- **Group:** wolf
- **States:** SEEKING_SHEEP, CARRYING_SHEEP, DEAD
- **Key methods:** take_damage(), die(), grab_sheep(), flash_red()

### WolfSpawner
- **File:** res://scripts/systems/wolf_spawner.gd
- **Extends:** Node2D
- **Key methods:** start_wave(wave_data), _spawn_wolf()

### WolfPathfinder
- **File:** res://scripts/systems/wolf_pathfinding.gd
- **Extends:** Node
- **Key methods:** register_obstacle(), find_nav_path(), world_to_grid(), grid_to_world()

### Fence
- **File:** res://scripts/systems/fence.gd
- **Extends:** StaticBody2D
- **Group:** obstacle
- **Key methods:** _build_fence() — creates 8 segments with configurable gaps

### TowerBase
- **File:** res://scripts/towers/tower_base.gd
- **Extends:** Node2D
- **Group:** tower
- **Signals emitted:** turret_clicked
- **Key methods:** setup(), check_placement_validity(), deploy(), find_best_target(), upgrade_attribute(), upgrade_element()

### ArrowTower
- **File:** res://scripts/towers/arrow_tower.gd
- **Extends:** TowerBase
- **Key methods:** fire() — creates Projectile with element effects

### CannonTower
- **File:** res://scripts/towers/cannon_tower.gd
- **Extends:** TowerBase
- **Key methods:** fire() — creates Cannonball with splash/element effects

### Projectile (Arrow)
- **File:** res://scripts/towers/projectile.gd
- **Extends:** Area2D
- **Group:** projectile
- **Element effects:** dot (fire), slow (ice), chain (lightning)

### Cannonball
- **File:** res://scripts/towers/cannonball.gd
- **Extends:** Area2D
- **Group:** projectile
- **Element effects:** splash, poison cloud, stun

### GameHUD
- **File:** res://scripts/ui/hud.gd
- **Extends:** Control
- **Signals received:** GameManager.gold_changed, wave_changed, phase_changed, game_over
- **Key methods:** show_tower_upgrade(), _populate_upgrade_buttons()

## Signal Map

- GameManager.phase_changed → Main._on_phase_changed, GameHUD._on_phase_changed
- GameManager.wave_changed → Main._on_wave_changed (→ spawner.start_wave), GameHUD._on_wave_changed
- GameManager.wolf_marked → Main._on_wolf_marked
- GameManager.gold_changed → GameHUD._on_gold_changed
- GameManager.game_over → GameHUD._on_game_over
- TowerBase.turret_clicked → Main._on_tower_clicked (→ hud.show_tower_upgrade)
- HUD button Pressed → Main._on_button_arrow_pressed / _on_button_cannon_pressed / _on_start_wave_pressed

## Groups

| Group | Members |
|-------|---------|
| wolf | Wolf instances |
| tower | TowerBase instances |
| sheep | Sheep |
| obstacle | Fence, deployed towers (CollisionBody) |
| projectile | Arrow projectiles, Cannonball |
| hazard | Poison cloud Area2D |

## Asset Hints

- Sheep sprite: cute round sheep, 32x32, white/cream
- Wolf sprites: 4 sizes (scout 24px, warrior 32px, tank 40px, boss 56px), gray/dark palette
- Arrow tower: wooden structure with bow, 48x48
- Cannon tower: stone structure with cannon barrel, 48x48
- Fence: wooden horizontal bars, tileable
- Background: green pasture, 1280x720
- Cave: dark rocky entrance, 80x80
- Projectiles: arrow (16x4), cannonball (12x12)
- UI: gold coin icon (16x16)
