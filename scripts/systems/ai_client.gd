extends Node
class_name AiDeepSeekClient

## Shared DeepSeek chat-completions client used by the AI directors.
## One in-flight request per client instance. Key loaded at runtime from
## env vars / Cursor settings. Never hardcode secrets.

signal completed(content: String, ok: bool)

const API_URL := "https://api.deepseek.com/chat/completions"
const SETTINGS_PATH := "Cursor/User/settings.json"

var model: String = "deepseek-v4-flash"
var request_timeout_sec: float = 4.0

var _http: HTTPRequest
var _requesting: bool = false


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = request_timeout_sec
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)


func is_requesting() -> bool:
	return _requesting


func request_chat(system_prompt: String, user_prompt: String, temperature: float = 0.6, max_tokens: int = 220) -> bool:
	if _requesting:
		return false
	var key := load_api_key()
	if key.is_empty():
		return false
	_http.timeout = request_timeout_sec
	var body := {
		"model": model,
		"temperature": temperature,
		"max_tokens": max_tokens,
		"thinking": {"type": "disabled"},
		"messages": [
			{"role": "system", "content": system_prompt},
			{"role": "user", "content": user_prompt},
		],
	}
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"Authorization: Bearer %s" % key,
	])
	var err := _http.request(API_URL, headers, HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		push_warning("AiDeepSeekClient: HTTPRequest failed to start (%s)" % error_string(err))
		return false
	_requesting = true
	return true


func _on_request_completed(_result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_requesting = false
	if response_code != 200:
		push_warning("AiDeepSeekClient: HTTP %d" % response_code)
		completed.emit("", false)
		return
	var text := body.get_string_from_utf8()
	var root: Variant = JSON.parse_string(text)
	if typeof(root) != TYPE_DICTIONARY:
		push_warning("AiDeepSeekClient: bad response JSON")
		completed.emit("", false)
		return
	var choices: Array = root.get("choices", [])
	if choices.is_empty():
		completed.emit("", false)
		return
	var message: Dictionary = choices[0].get("message", {})
	var content := str(message.get("content", "")).strip_edges()
	completed.emit(content, not content.is_empty())


## Extract the first {...} JSON object from a model reply (handles code fences).
static func extract_json_object(content: String) -> Variant:
	var raw := content.strip_edges()
	var start := raw.find("{")
	var end := raw.rfind("}")
	if start < 0 or end <= start:
		return null
	raw = raw.substr(start, end - start + 1)
	return JSON.parse_string(raw)


static func load_api_key() -> String:
	var env := OS.get_environment("DEEPSEEK_API_KEY")
	if env.is_empty():
		env = OS.get_environment("deepseekAPI")
	if not env.is_empty():
		return env.strip_edges()
	var appdata := OS.get_environment("APPDATA")
	if appdata.is_empty():
		return ""
	var path := appdata.path_join(SETTINGS_PATH)
	if not FileAccess.file_exists(path):
		return ""
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var text := f.get_as_text()
	var marker := "deepseekAPI"
	var idx := text.find(marker)
	if idx < 0:
		return ""
	var colon := text.find(":", idx)
	if colon < 0:
		return ""
	var q1 := text.find("\"", colon)
	if q1 < 0:
		return ""
	var q2 := text.find("\"", q1 + 1)
	if q2 < 0:
		return ""
	return text.substr(q1 + 1, q2 - q1 - 1).strip_edges()
