#!/usr/bin/env python3
"""Verify that a KiCad PCB is single-layer.

Usage:
    python3 scripts/check_single_layer.py <board.kicad_pcb> <layer_name>

Checks:
  - via count == 0 (PCB_VIA)
  - every track is on the given copper layer (e.g. B.Cu)

Prints a JSON report and exits with code 1 on any violation.
"""

import json
import os
import sys

try:
    from pcbnew import pcbnew, PCB_VIA, PCB_TRACK
except Exception as exc:  # pragma: no cover
    print(json.dumps({"error": f"pcbnew not available: {exc}"}))
    sys.exit(2)


def main() -> int:
    if len(sys.argv) != 3:
        print(json.dumps({"error": "Usage: check_single_layer.py <board.kicad_pcb> <layer>"}))
        return 2

    board_path = os.path.abspath(sys.argv[1])
    target_layer = sys.argv[2]

    board = pcbnew.LoadBoard(board_path)
    if board is None:
        print(json.dumps({"error": "failed to load board"}))
        return 2

    violations = []
    via_count = 0
    track_count = 0
    off_layer_tracks = []

    for item in board.GetTracks():
        if item.Type() == PCB_VIA:
            via_count += 1
        elif item.Type() == PCB_TRACK:
            track_count += 1
            layer_name = board.GetLayerName(item.GetLayer())
            if layer_name != target_layer:
                off_layer_tracks.append({
                    "net": item.GetNetname(),
                    "layer": layer_name,
                    "start": [item.GetStart().x, item.GetStart().y],
                    "end": [item.GetEnd().x, item.GetEnd().y],
                })

    if via_count > 0:
        violations.append(f"{via_count} via(s) found (single-layer must have 0)")

    if off_layer_tracks:
        violations.append(
            f"{len(off_layer_tracks)} track(s) not on {target_layer}: {off_layer_tracks[:3]}"
        )

    report = {
        "board": board_path,
        "target_layer": target_layer,
        "via_count": via_count,
        "track_count": track_count,
        "off_layer_tracks": off_layer_tracks,
        "violations": violations,
        "passed": len(violations) == 0,
    }

    print(json.dumps(report, indent=2))
    return 1 if violations else 0


if __name__ == "__main__":
    sys.exit(main())
