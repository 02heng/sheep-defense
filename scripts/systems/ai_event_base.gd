extends RefCounted
class_name AiEventBase

## Base class for AI-generated runtime events (wave 100+ enemy director).
## Generated scripts MUST start with `extends AiEventBase` and may only
## interact with the game through the AiEventContext passed into each hook.
## Hooks are optional; override only what the event needs.


## Called once per wave while the event is active (after wave modifiers apply).
func on_wave_start(_ctx: AiEventContext) -> void:
	pass


## Called every frame during combat while the event is active.
func on_tick(_ctx: AiEventContext, _delta: float) -> void:
	pass


## Called for each wolf spawned while the event is active. `wolf` may be null in dry-run.
func on_wolf_spawned(_ctx: AiEventContext, _wolf) -> void:
	pass


## Called when the event period ends.
func on_wave_end(_ctx: AiEventContext) -> void:
	pass
