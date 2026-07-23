#!/usr/bin/env python3
"""Generate only combo (stat×elem / morph×elem) assets via Agnes."""
from __future__ import annotations

import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GEN = ROOT / "tools" / "generate_sprites.py"

# Import combo names without loading Agnes networking by exec'ing builder only.
sys.path.insert(0, str(ROOT / "tools"))
import generate_sprites as gs  # noqa: E402

names = [a.name for a in gs.COMBO_ASSETS]
print(f"Generating {len(names)} combo assets...")
cmd = [sys.executable, str(GEN), "--skip-existing", "--only", *names]
raise SystemExit(subprocess.call(cmd))
