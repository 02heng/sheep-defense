#!/usr/bin/env python3
"""Watch combo asset generation until finished; print progress."""
from __future__ import annotations

import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SPRITES = ROOT / "assets" / "sprites"
LOG = ROOT / "tools" / "generate_combo_log.txt"
PIDFILE = ROOT / "tools" / "generate_combo.watch"


def combo_names() -> list[str]:
    names: list[str] = []
    for line, elems, pref in [
        ("arrow", ["fire", "ice", "lightning"], "arrow"),
        ("cannon", ["explosive", "poison", "shock"], "cannonball"),
        ("shock", ["stun", "slow", "burn"], "shock"),
    ]:
        for stat in ["speed", "range", "power"]:
            for elem in elems:
                names.append(f"tower_{line}_{stat}_{elem}")
                names.append(f"{pref}_{stat}_{elem}")
    for morph, elems, pk in [
        ("thorn", ["fire", "ice", "lightning"], "thorn"),
        ("catapult", ["fire", "ice", "lightning"], "catapult"),
        ("grenade", ["explosive", "poison", "shock"], "grenade"),
        ("gas_cannon", ["explosive", "poison", "shock"], "gas_cannon"),
        ("chain_shock", ["stun", "slow", "burn"], "chain_shock"),
        ("stasis", ["stun", "slow", "burn"], "stasis"),
    ]:
        for elem in elems:
            names.append(f"tower_{morph}_{elem}")
            names.append(f"{pk}_{elem}")
    return names


def count_done(names: list[str]) -> int:
    n = 0
    for name in names:
        p = SPRITES / f"{name}.png"
        if p.exists() and p.stat().st_size > 200:
            n += 1
    return n


def generator_alive() -> bool:
    import subprocess

    r = subprocess.run(
        ["wmic", "process", "where", "name='python.exe'", "get", "CommandLine"],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    text = r.stdout or ""
    return ("generate_sprites.py" in text) or ("generate_combos.py" in text)


def main() -> None:
    names = combo_names()
    total = len(names)
    last = -1
    idle_rounds = 0
    while True:
        done = count_done(names)
        if done != last:
            print(f"PROGRESS {done}/{total}", flush=True)
            last = done
            idle_rounds = 0
        else:
            idle_rounds += 1

        log_tail = ""
        if LOG.exists():
            log_tail = LOG.read_text(encoding="utf-8", errors="replace")[-500:]

        if done >= total:
            print(f"DONE_ALL {done}/{total}", flush=True)
            print(log_tail, flush=True)
            return

        alive = generator_alive()
        # If no generator and count stalled for a while, treat as finished (maybe crashed).
        if not alive and idle_rounds >= 3:
            print(f"DONE_FINAL {done}/{total}", flush=True)
            print(log_tail, flush=True)
            return

        # Also detect explicit done line in log
        if "done:" in log_tail.lower() and not alive:
            print(f"DONE_FINAL {done}/{total}", flush=True)
            print(log_tail, flush=True)
            return

        time.sleep(45)


if __name__ == "__main__":
    main()
