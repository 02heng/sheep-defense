# Project Memory — Sheep Defense

## Discoveries

### 2026-05-13: HUD inline nodes fail in Godot 4
Godot 4 `.tscn` format=3 with inline child nodes under a scripted Control randomly drops children at runtime. Workaround: make HUD a separate `.tscn` scene file instantiated via `instance=ExtResource()`. This is now done.

### 2026-05-13: Godot cache causes stale scene
`.godot/` directory can cache old scene versions. When nodes appear in `.tscn` but not at runtime, nuke `.godot/` entirely. Godot regenerates on next open.

### Godot 4 Scene Format (format=3)
- Uses `parent="NodeName"` instead of nested structure
- `instance=ExtResource("X")` for PackedScene instantiation
- `script = ExtResource("X")` for script attachment
- `load_steps` must match: ext_resources + sub_resources + 1 (scene itself)

## GDScript Gotchas

### Onready vs Ready
- `@onready var x = $Child` runs before `_ready()` user code
- `get_node()` in `_ready()` is equivalent but more verbose
- Children are guaranteed available in both

### Type Inference
- `:=` fails on Variant-returning calls (`abs()`, `clamp()`, dict access)
- Use explicit `: Type` annotation when inference would fail

### Setter/Getter
- NOT called during initialization (`var x: int = 5` won't trigger setter)
- Use `self.prop = value` to force setter call after init

### Signal Connection
- `signal_name.connect(callable)` — no return value
- `signal_name.emit(args)` — preferred over deprecated `emit_signal()`
- Bind args: `signal.connect(func(x): ...)` or `signal.connect(method.bind(arg))`

## Architecture Decisions

### Towers as Obstacles
- TowerBase has StaticBody2D (CollisionBody) that blocks wolves physically
- Disabled during placement preview, enabled on deploy
- WolfPathfinder registers obstacles when towers deploy
- This is the core mechanic: towers = weapons + walls

### Upgrade System
- Two mutually exclusive paths: attribute (stats) vs element (effects)
- Locked in on first upgrade choice
- Arrow elements: fire (DoT), ice (slow), lightning (chain)
- Cannon elements: explosive (bigger AoE), poison (cloud), shock (stun)

### No Selling Towers
- Design choice: towers are permanent walls, can't be sold
- Reinforces the "tower as obstacle" pillar

### 2026-05-13: MCP Pro installed
Godot MCP Pro v1.13.1 installed. Addon at `addons/godot_mcp/`, server at `D:/godot-mcp-pro/server/`. MCP config at `.mcp.json` using --lite mode (81 tools). Requires Godot editor to be running with plugin enabled.

## Fixed Issues (2026-05-13)

- Wolf movement: velocity set from pathfinding waypoints, connected to WolfPathfinder
- Tower CollisionBody: CollisionShape2D added to both arrow and cannon tower scenes
- Cave detection: CaveDetector Area2D added, triggers end_game when wolf carries sheep in
- Wave completion: `check_wave_complete()` correctly checks all wolves dead + spawner done
- Wolf spawner: wolf_spawned signal added, pathfinder reference wired
- Fence: segments registered as pathfinding obstacles
- Tower deploy: registers as obstacle in pathfinding
- Collision layers: sheep layer=8, wolf detection mask=8, cave detection mask=2

## Fixed Issues (2026-05-13, session 2)

### Pollinations API returns JPEG, not PNG
- `image.pollinations.ai` returns JPEG data even when saved as `.png`
- Godot 4 strictly validates file headers — JPEG magic bytes in `.png` = load failure
- Fix: convert with Python Pillow `Image.open().convert('RGBA').save('file.png', 'PNG')`
- Requires proxy (`127.0.0.1:7897`) to access from China
- Rate limit: 1 request queued per IP max — send serially, never parallel

### CanvasLayer blocks 2D world
- Godot's CanvasLayer renders ABOVE the 2D world by default
- Opaque ColorRect in CanvasLayer completely hides game world sprites
- Fix: keep only HUD in CanvasLayer, put background in 2D world (with z_index = -10)

### Texture sizes matter
- Pollinations generates 768×768 images by default
- For 1280×720 viewport, sprites should be 16-128px depending on type
- Sheep at 1152×1152 (768 × 1.5 scale) covers entire viewport
- Fix: resize all textures with Pillow to game-appropriate sizes before import

### @onready is null before add_child
- `@onready var sprite = $Sprite2D` only initializes when node enters scene tree
- Calling `setup()` after `instantiate()` but before `add_child()` = sprite is null
- Fix: `add_child(node)` first, THEN `node.setup()`

### 2026-07-05: Agnes AI sprite pipeline
- Tool: `tools/generate_sprites.py` — reads `agenesAPIKey` from Cursor settings.json (JSONC with comments, parse via regex)
- API: `POST https://apihub.agnes-ai.com/v1/images/generations`, model `agnes-image-2.0-flash`
- Magenta (#FF00FF) background + `chroma_key_magenta` for transparency
- Godot path: `D:/godot/Godot_v4.6.2-stable_win64_console.exe`
- MCP: `D:/godot-mcp-pro/server/build/index.js --lite`, port 6505, requires Godot editor open
- Claude-Code-Game-Studios: `D:/dev/Claude-Code-Game-Studios`

### 2026-07-05: GDScript ternary type inference
- `var restore := Color.WHITE if sprite.texture else Data.WOLVES[wolf_type]["color"]` fails in Godot 4.6 — branches have incompatible inferred types
- Fix: explicit annotation `var restore: Color = ...`

### 2026-07-05: Shock Tower added
- Third tower type per SPEC.md — AOE pulse, no single target required
- Overrides `_on_attack_timer_timeout()` to fire when any wolf in range
- VFX: `shock_wave` expanding blue rings in VFXManager
