# AI Wave Event Director (Phase A) — Design Spec

**Date:** 2026-07-24  
**Status:** Implementing Phase A; Phase C deferred  
**Project:** Sheep Defense

## Goal

Use DeepSeek chat API so that when a new event period rolls (wave > 10), events are chosen from the **existing** pool based on the player's current tower composition. Failures fall back to random picks.

## Phase A (now)

| Topic | Choice |
|---|---|
| API | DeepSeek `POST https://api.deepseek.com/chat/completions` |
| Model | `deepseek-v4-flash` (non-thinking) |
| Key | Read at runtime from Cursor `settings.json` → `deepseekAPI`, or env `DEEPSEEK_API_KEY` / `deepseekAPI`. **Never commit the key.** |
| Timing | Prefetch during intermission when next wave will roll a new period; consume at `start_next_wave` |
| Output | JSON `{"kinds":["SWARM","FATIGUE"],"reason":"..."}` validated against `WaveEvents.ACTIVE_POOL`, capped by `max_active_events` |
| Fallback | `WaveEvents.pick_kinds_for_wave` on timeout / HTTP error / bad JSON |
| Waves 1–10 | Unchanged (no events) |

## Phase C (later)

AI invents new named events and registers them into the runtime pool with mapped effect fields. Not in this change set.

## Files

- `scripts/autoload/AiEventDirector.gd` — HTTP client + prompt + parse
- `project.godot` — autoload
- `scripts/autoload/GameManager.gd` — prefetch / consume
- `scripts/systems/wave_events.gd` — `kind_from_name` helper

## Success

1. After wave 10, a new period can show AI-picked labels with a short reason (optional HUD)
2. Offline / bad key / timeout → game still runs with random events
3. No API key in git
