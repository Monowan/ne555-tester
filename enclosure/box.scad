// enclosure/box.scad — YAPP_Box-based enclosure for Orange Pi Zero companion PCB
// Smoke-test template: uses snapJoins + pcbStands from YAPP_Box (mounted at /tmp/YAPP_Box via OPENSCADPATH).
//
// Adjust DIMENSIONS to match your board. Build:
//   OPENSCADPATH=/tmp/YAPP_Box openscad -o box.stl box.scad

include <YAPP_Box.scad>;

// ---- Board dimensions (mm) ----
board_w = 65;
board_l = 45;
board_t = 1.6;
margin   = 2.0;
wall_t   = 2.0;
lid_t    = 1.5;

// ---- Derived ----
box_w = board_w + 2 * margin;
box_l = board_l + 2 * margin;
box_h = 18.0;

// ---- Base with PCB stands ----
module base() {
    difference() {
        hull() {
            translate([0, 0, 0]) cube([box_w, box_l, wall_t]);
        }
        // PCB mounting stands (posts)
        for (pos = [[margin, margin],
                    [box_w - margin, margin],
                    [margin, box_l - margin],
                    [box_w - margin, box_l - margin]]) {
            translate([pos[0], pos[1], wall_t])
                cylinder(h = board_t + 1.0, d = 3.0, center = true);
        }
        // Board cutout
        translate([margin, margin, -1])
            cube([board_w, board_l, wall_t + board_t + 2]);
    }
}

// ---- Lid with snap joins ----
module lid() {
    difference() {
        hull() {
            translate([0, 0, box_h - lid_t]) cube([box_w, box_l, lid_t]);
        }
        // Ventilation slots
        for (i = [0:3]) {
            translate([margin + i * 8, box_l / 2, box_h - lid_t])
                rotate([0, 90, 0])
                cube([4, 6, lid_t + 1]);
        }
    }
}

union() {
    base();
    translate([0, 0, wall_t]) lid();
}
