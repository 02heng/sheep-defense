extends RefCounted
class_name AiEventFactory

## Validation pipeline for AI-generated event scripts.
## 1. static blacklist scan  2. GDScript parse check  3. dry-run of all hooks.
## Only scripts passing all three stages are allowed into the event library.

const MAX_SOURCE_CHARS := 6000
const REQUIRED_HEADER := "extends AiEventBase"

## Any occurrence anywhere in the source rejects the script. Coarse on purpose:
## generated events only ever need the ctx API, so false positives are cheap.
const FORBIDDEN_TOKENS := [
	"OS.", "FileAccess", "DirAccess", "HTTPRequest", "HTTPClient",
	"load(", "preload(", "ResourceLoader", "ResourceSaver", "ProjectSettings",
	"get_tree", "get_node", "get_parent", "get_children", "get_main_loop",
	"Engine.", "queue_free", ".free(", "free()",
	"class_name", "await", "yield", "while",
	"Thread", "Mutex", "Semaphore", "WorkerThreadPool",
	"call_deferred", "set_deferred", "Expression", "GDScript",
	"assert(", "breakpoint", "quit", "/root", "set_script", "source_code",
	"func _", "signal ", "emit_signal", ".connect(", "instantiate",
	"get_script", "duplicate(", "JavaScriptBridge", "ClassDB",
	"Input.", "DisplayServer", "RenderingServer", "PhysicsServer",
	"AudioServer", "TranslationServer", "process_mode",
	"wolf.type",  # Wolf uses wolf_type, not type
]

const HOOK_NAMES := ["on_wave_start", "on_tick", "on_wolf_spawned", "on_wave_end"]


## Stand-in wolf for factory dry-runs (real hook may receive null during validation).
class MockWolf:
	var wolf_type: String = "scout"
	var global_position: Vector2 = Vector2(640.0, 360.0)

	var position: Vector2:
		get:
			return global_position


## Returns {"ok": bool, "script": GDScript or null, "error": String}.
static func build(source: String) -> Dictionary:
	var src := str(source).strip_edges()
	if src.is_empty():
		return _fail("empty source")
	if src.length() > MAX_SOURCE_CHARS:
		return _fail("source too long (%d chars)" % src.length())

	# Stage 1: header + blacklist.
	if not src.begins_with(REQUIRED_HEADER):
		return _fail("first line must be '%s'" % REQUIRED_HEADER)
	for token in FORBIDDEN_TOKENS:
		if token in src:
			return _fail("forbidden token: %s" % token)

	# Stage 2: parse check.
	var script := GDScript.new()
	script.source_code = src
	var err := script.reload()
	if err != OK:
		return _fail("parse error (%s)" % error_string(err))
	if not script.can_instantiate():
		return _fail("script cannot instantiate")

	# Stage 3: instantiate + dry-run every hook with a no-op context.
	var inst: Variant = script.new()
	if inst == null or not inst is AiEventBase:
		return _fail("script does not extend AiEventBase")
	var ctx := AiEventContext.new()
	ctx.dry_run = true
	var ev := inst as AiEventBase
	var mock_wolf := MockWolf.new()
	ev.on_wave_start(ctx)
	ev.on_tick(ctx, 0.016)
	ev.on_wolf_spawned(ctx, mock_wolf)
	ev.on_wave_end(ctx)

	return {"ok": true, "script": script, "error": ""}


static func _fail(reason: String) -> Dictionary:
	return {"ok": false, "script": null, "error": reason}
