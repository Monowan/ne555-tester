# Hardware — Orange Pi Zero companion board

This directory holds the KiCad source files for the companion PCB:

- `board.kicad_sch` — schematic (smoke-test if missing)
- `board.kicad_pcb` — single-layer PCB (B.Cu only, 0Ω jumpers for layer-1 routing)
- `config.kibot.yaml` — fabrication/export config (Gerber, drill, BOM, PDF, iBoM, STEP, 3D renders)

## Design rules

- Single copper layer: **B.Cu** only.
- No vias. Use 0Ω jumpers (R_0R) to cross traces on the same layer.
- Keep connectors and text inside the board outline for the enclosure.

## CI

Pipeline runs on GitHub Actions (`ghcr.io/inti-cmnb/kicad10_auto_full:latest`):

1. ERC → FreeRouting single-layer route → DRC → single-layer check → kibot outputs.
2. OpenSCAD enclosure (YAPP_Box) + typst report.

Local orchestration: `scripts/ci_run.sh` (reads `.env`, pushes to `main`, polls Actions, downloads `final-bundle`).
