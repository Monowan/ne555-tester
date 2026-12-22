#!/usr/bin/env python3
"""Route a KiCad PCB on a single copper layer using FreeRouting (Specctra DSN/SES).

Usage:
    python3 scripts/route_single_layer.py <board.kicad_pcb> <freerouting-cli>

This script:
  1. Opens the board with pcbnew.
  2. Exports a Specctra DSN file to /tmp.
  3. Runs freerouting-cli headless (-de -do --gui.enabled=false) with
     --router.layers.routable=true,false (only F.Cu routable for NE555 tester).
  4. Imports the resulting .ses back into pcbnew.
  5. Saves the board.
"""

import os
import sys
import subprocess
import tempfile

try:
    from pcbnew import pcbnew
except Exception as exc:  # pragma: no cover - KiCad not installed locally
    print(f"ERROR: pcbnew is not available: {exc}", file=sys.stderr)
    sys.exit(2)


def main() -> int:
    if len(sys.argv) != 3:
        print("Usage: route_single_layer.py <board.kicad_pcb> <freerouting-cli>", file=sys.stderr)
        return 2

    board_path = os.path.abspath(sys.argv[1])
    fr_cli = sys.argv[2]

    if not os.path.isfile(board_path):
        print(f"ERROR: board not found: {board_path}", file=sys.stderr)
        return 2
    if not os.path.isfile(fr_cli):
        print(f"ERROR: freerouting-cli not found: {fr_cli}", file=sys.stderr)
        return 2

    board = pcbnew.LoadBoard(board_path)
    if board is None:
        print("ERROR: failed to load board", file=sys.stderr)
        return 2

    workdir = tempfile.mkdtemp(prefix="pcb_route_")
    dsn_path = os.path.join(workdir, "board.dsn")
    ses_path = os.path.join(workdir, "board.ses")

    # 1. Export Specctra DSN
    try:
        board.ExportSpecctraDSN(dsn_path)
    except Exception as exc:  # pragma: no cover
        print(f"ERROR: ExportSpecctraDSN failed: {exc}", file=sys.stderr)
        return 2
    if not os.path.exists(dsn_path):
        print("ERROR: DSN file was not produced", file=sys.stderr)
        return 2

    # 2. Run FreeRouting headless (single layer: F.Cu routable -> true,false)
    cmd = [
        fr_cli,
        "-de",
        "-do",
        "--router.layers.routable=true,false",
        "--gui.enabled=false",
        dsn_path,
    ]
    print("Running:", " ".join(cmd))
    result = subprocess.run(cmd, cwd=workdir, text=True, capture_output=True)
    print(result.stdout)
    if result.returncode != 0:
        print(result.stderr, file=sys.stderr)
        print("ERROR: freerouting-cli failed", file=sys.stderr)
        return 2

    # Find the produced SES file
    ses_candidates = [os.path.join(workdir, f) for f in os.listdir(workdir) if f.endswith(".ses")]
    if not ses_candidates:
        # FreeRouting may write next to the DSN
        ses_candidates = [dsn_path.replace(".dsn", ".ses")]
    ses_path = ses_candidates[0]
    if not os.path.exists(ses_path):
        print(f"ERROR: SES file not found: {ses_path}", file=sys.stderr)
        return 2

    # 3. Import Specctra SES
    try:
        board.ImportSpecctraSES(ses_path)
    except Exception as exc:  # pragma: no cover
        print(f"ERROR: ImportSpecctraSES failed: {exc}", file=sys.stderr)
        return 2

    # 4. Save board
    try:
        pcbnew.SaveBoard(board_path, board)
    except Exception as exc:  # pragma: no cover
        print(f"ERROR: SaveBoard failed: {exc}", file=sys.stderr)
        return 2

    print(f"OK: routed board saved to {board_path}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
