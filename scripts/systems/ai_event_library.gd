extends RefCounted
class_name AiEventLibrary

## Persistent library of AI-generated events ("总事件库").
## Sources live in user://ai_events/<id>.gd, metadata in manifest.json.
## Every entry is re-validated through AiEventFactory on load, so a script
## that somehow became unsafe or broken is disabled instead of executed.

const DIR_PATH := "user://ai_events"
const MANIFEST_PATH := "user://ai_events/manifest.json"
const MAX_FAILS := 2

## id -> {id, name, description, created_wave, enabled, fail_count, source}
var entries: Dictionary = {}
var _scripts: Dictionary = {}


func load_all() -> void:
	entries.clear()
	_scripts.clear()
	DirAccess.make_dir_recursive_absolute(DIR_PATH)
	if not FileAccess.file_exists(MANIFEST_PATH):
		return
	var f := FileAccess.open(MANIFEST_PATH, FileAccess.READ)
	if f == null:
		return
	var data: Variant = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_ARRAY:
		return
	var dirty := false
	for item in data:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var id := str(item.get("id", "")).strip_edges()
		if id.is_empty():
			continue
		var entry := {
			"id": id,
			"name": str(item.get("name", id)),
			"description": str(item.get("description", "")),
			"created_wave": int(item.get("created_wave", 0)),
			"enabled": bool(item.get("enabled", true)),
			"fail_count": int(item.get("fail_count", 0)),
			"source": "",
		}
		var src_path := "%s/%s.gd" % [DIR_PATH, id]
		if FileAccess.file_exists(src_path):
			var sf := FileAccess.open(src_path, FileAccess.READ)
			if sf != null:
				entry["source"] = sf.get_as_text()
		if str(entry["source"]).is_empty():
			entry["enabled"] = false
		if bool(entry["enabled"]):
			var built := AiEventFactory.build(str(entry["source"]))
			if built.get("ok", false):
				_scripts[id] = built["script"]
			else:
				push_warning("AiEventLibrary: disabling '%s' (%s)" % [id, str(built.get("error", ""))])
				entry["enabled"] = false
				entry["fail_count"] = int(entry["fail_count"]) + 1
				dirty = true
		entries[id] = entry
	if dirty:
		_write_manifest()


## Persist a freshly validated event and keep its compiled script hot.
func save_event(id: String, display_name: String, description: String, wave: int, source: String, script: GDScript) -> void:
	id = sanitize_id(id)
	if id.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(DIR_PATH)
	var sf := FileAccess.open("%s/%s.gd" % [DIR_PATH, id], FileAccess.WRITE)
	if sf != null:
		sf.store_string(source)
	entries[id] = {
		"id": id,
		"name": display_name if not display_name.is_empty() else id,
		"description": description,
		"created_wave": wave,
		"enabled": true,
		"fail_count": 0,
		"source": source,
	}
	_scripts[id] = script
	_write_manifest()


func has(id: String) -> bool:
	return entries.has(id) and bool(entries[id].get("enabled", false))


func get_entry(id: String) -> Dictionary:
	return entries.get(id, {})


func instantiate(id: String) -> AiEventBase:
	if not has(id):
		return null
	var script: GDScript = _scripts.get(id)
	if script == null:
		return null
	var inst: Variant = script.new()
	return inst as AiEventBase if inst is AiEventBase else null


## Track a validation/activation failure; disable at MAX_FAILS.
func record_failure(id: String) -> void:
	if not entries.has(id):
		return
	var entry: Dictionary = entries[id]
	entry["fail_count"] = int(entry.get("fail_count", 0)) + 1
	if int(entry["fail_count"]) >= MAX_FAILS:
		entry["enabled"] = false
		_scripts.erase(id)
		push_warning("AiEventLibrary: '%s' disabled after repeated failures" % id)
	entries[id] = entry
	_write_manifest()


func enabled_count() -> int:
	var n := 0
	for id in entries:
		if bool(entries[id].get("enabled", false)):
			n += 1
	return n


## Compact catalog sent back to the model so it can reuse instead of recreate.
func summary_for_prompt(max_entries: int = 20) -> String:
	var lines: PackedStringArray = []
	for id in entries:
		if lines.size() >= max_entries:
			break
		var e: Dictionary = entries[id]
		if not bool(e.get("enabled", false)):
			continue
		lines.append("- %s | %s | %s" % [id, str(e.get("name", "")), str(e.get("description", "")).left(60)])
	if lines.is_empty():
		return "(library empty)"
	return "\n".join(lines)


static func sanitize_id(raw: String) -> String:
	var out := ""
	for ch in raw.strip_edges().to_lower():
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_":
			out += ch
	return out.left(48)


func _write_manifest() -> void:
	var list: Array = []
	for id in entries:
		var e: Dictionary = entries[id]
		list.append({
			"id": e["id"],
			"name": e["name"],
			"description": e["description"],
			"created_wave": e["created_wave"],
			"enabled": e["enabled"],
			"fail_count": e["fail_count"],
		})
	var f := FileAccess.open(MANIFEST_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(list, "\t"))
