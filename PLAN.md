# Game Plan: Sheep Defense

## Risk Tasks

### 1. Wolf Pathfinding + Collision with Towers
- **Why isolated:** A* pathfinding must dynamically update when towers are placed; wolves must path around tower StaticBody2D obstacles. Grid-based A* with runtime obstacle registration is algorithmically complex — wrong implementation causes wolves to walk through walls or freeze.
- **Approach:** WolfPathfinder already has AStar2D grid. Fence segments register as obstacles. Towers register on deploy. Wolves call `find_nav_path()` each frame, set velocity toward next waypoint. Use NavigationAgent2D as fallback if A* fails.
- **Verify:** Wolves navigate around placed towers, enter through fence gaps, reach sheep. No wolves clipping through towers or fence segments.

### 2. Wolf Sheep Grab + Carry + Return Loop
- **Why isolated:** Multi-step state machine (seek→grab→carry→cave) with reparenting sheep sprite, sheep release on wolf death, wolf reaching cave = game over. State transitions must be airtight.
- **Approach:** Wolf state machine (SEEKING_SHEEP, CARRYING_SHEEP, DEAD). On grab: reparent sheep to wolf. On death: release sheep (return to initial pos). On reaching cave while carrying: emit game_over.
- **Verify:** Wolf grabs sheep → carries toward cave. Kill wolf → sheep returns to pen. Wolf reaches cave with sheep → DEFEAT screen.

### 3. Tower Placement Collision Validation
- **Why isolated:** Preview must check overlap with existing towers, fence, and wolves. Collision detection uses deferred `set_deferred("disabled", true)` — timing issues can cause false positives/negatives.
- **Approach:** TowerBase.check_placement_validity() checks overlapping bodies from CollisionBody. When disabled (pre-deploy), bodies should not collide. Verify the enable/disable sequence is correct.
- **Verify:** Red preview when overlapping tower/fence. Green when clear. Cannot place on invalid spot. Placed tower blocks wolf movement.

## Main Build

### Systems to Complete
- Wolf movement → velocity set from pathfinding waypoints
- Fence collision → wolves collide with fence segments (collision_layer/mask config)
- Cave detection → Area2D at cave position, wolf entering triggers wolf_reached_cave
- Tower collision shapes → add CollisionShape2D to CollisionBody in tower scenes
- Wave completion detection → fix all_wolves_in_wave_dead logic
- Game loop → PREP (place towers) → COMBAT (wolves spawn, fight) → PREP or GAME_OVER
- Upgrade system → gold cost, stat changes, element effects work at runtime
- Win condition → all 10 waves cleared

### Assets Needed
- **Sheep sprite** — cute sheep, ~32x32, white/fluffy
- **Wolf sprites** — 4 variants (scout/warrior/tank/boss), gray/brown/black/red, ~32-48px
- **Arrow Tower sprite** — wooden tower with bow, ~48x48
- **Cannon Tower sprite** — stone tower with cannon, ~48x48
- **Fence texture** — wooden fence segments
- **Ground/grass background** — tileable green
- **Cave sprite** — dark cave entrance
- **Projectile sprites** — arrow, cannonball
- **UI icons** — gold coin, wave icon, heart

### Verify
- Movement: wolves path around towers, through fence gaps
- Animation: sheep flashes/tints when grabbed
- Physics: towers block wolves, projectiles hit wolves
- UI: gold updates, wave counter, phase label, upgrade buttons, game over screen
- Game flow: PREP → COMBAT cycle, game over on sheep captured, victory on wave 10 clear
- No visual glitches, no missing textures
- reference.png consistency: color palette, scale, visual density
- Presentation proof bundle: screenshots/result/1/video.mp4
