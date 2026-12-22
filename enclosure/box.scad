// enclosure/box.scad — Parametric OpenSCAD enclosure for NE555/LM555 Tester PCB
// Two halves (bottom + top) on M2 screws, no snap fits.
// Coordinates of all holes are extracted from the real board.kicad_pcb.
// Usage:
//   openscad -D part="bottom" -o box_bottom.stl box.scad
//   openscad -D part="top" -o box_top.stl box.scad
//   openscad -D part="exploded" -o box_exploded.stl box.scad

/* [Board] */
board_w = 60;      // PCB width  [mm]
board_l = 45;      // PCB length [mm]
board_t = 1.6;     // PCB thickness [mm]

/* [Box] */
margin   = 2.0;    // gap between PCB and inner walls
wall_t   = 2.0;    // wall thickness
lid_t    = 1.5;    // lid thickness
box_h    = 18.0;   // total box height

box_w = board_w + 2 * margin;
box_l = board_l + 2 * margin;

/* [Mounting holes] — 4 corners, Ø3.0 mm on PCB */
mount_holes = [
    [2.54, 2.54],
    [57.46, 2.54],
    [2.54, 42.46],
    [57.46, 42.46]
];

/* [LED hole] — centred over LED at (25.4, 35.56) on PCB */
led_pos = [25.4, 35.56];
led_dia = 3.5;

/* [Power cable slot] — near J1 at (15.24, 25.4) */
cable_slot_x = 15.24;
cable_slot_y = 25.4;
cable_slot_w = 6.0;
cable_slot_h = 3.0;

/* [U1 window] — over DIP-8 at (25.4, 15.24), row spacing 7.62 */
u1_x = 25.4;
u1_y = 15.24;
u1_w = 15.0;   // window width over DIP-8 body
u1_h = 10.0;   // window height over DIP-8 body

/* [M2 screws] */
screw_dia   = 2.0;   // M2 screw
screw_hole  = 2.2;   // clearance hole in lid
screw_cbore = 4.0;   // countersink head
screw_tap   = 1.75;  // self-tapping hole in bottom standoffs

/* [Derived] */
box_w = board_w + 2 * margin;
box_l = board_l + 2 * margin;
bottom_h = 6.0;   // bottom wall height
lid_h    = lid_t;

module screw_hole(d, h) {
    cylinder(d = d, h = h, center = true);
}

module mount_standoff(pos) {
    translate([pos[0], pos[1], bottom_h])
        cylinder(h = board_t + 1.0, d = 3.0, center = true);
}

module bottom() {
    difference() {
        // Outer base
        hull() {
            translate([0, 0, 0]) cube([box_w, box_l, bottom_h]);
        }

        // PCB cutout
        translate([margin, margin, -1])
            cube([board_w, board_l, bottom_h + board_t + 2]);

        // Mounting standoffs (holes for self-tapping M2 in plastic)
        for (pos = mount_holes) {
            translate([pos[0], pos[1], bottom_h])
                cylinder(h = board_t + 2.0, d = screw_tap, center = true);
        }

        // LED hole (through bottom wall)
        translate([led_pos[0], led_pos[1], bottom_h / 2])
            cylinder(h = bottom_h + 2, d = led_dia, center = true);

        // Cable slot (through side wall near J1)
        translate([cable_slot_x, 0, bottom_h / 2])
            cube([cable_slot_w, cable_slot_h, bottom_h + 2]);
    }

    // Silkscreen marks on bottom outside
    color("white") {
        translate([led_pos[0] - 1, led_pos[1] - 1, bottom_h - 0.2])
            linear_extrude(0.2) text("LED", size = 3, halign = "center");
        for (pos = mount_holes) {
            translate([pos[0] - 1.5, pos[1] - 1.5, bottom_h - 0.2])
                linear_extrude(0.2) text("M2", size = 2.5, halign = "center");
        }
    }
}

module lid() {
    difference() {
        // Outer lid
        hull() {
            translate([0, 0, 0]) cube([box_w, box_l, lid_h]);
        }

        // Mounting clearance holes (Ø2.2 + countersink Ø4.0)
        for (pos = mount_holes) {
            translate([pos[0], pos[1], lid_h / 2]) {
                cylinder(h = lid_h + 1, d = screw_hole, center = true);
                cylinder(h = 2.0, d = screw_cbore, center = true);
            }
        }

        // LED hole
        translate([led_pos[0], led_pos[1], lid_h / 2])
            cylinder(h = lid_h + 2, d = led_dia, center = true);

        // Cable slot
        translate([cable_slot_x, 0, lid_h / 2])
            cube([cable_slot_w, cable_slot_h, lid_h + 2]);

        // U1 window with chamfer
        translate([u1_x - u1_w / 2, u1_y - u1_h / 2, -1])
            cube([u1_w, u1_h, lid_h + 2]);
    }

    // Pin 1 mark on lid
    color("white") {
        translate([u1_x - 3, u1_y + u1_h / 2 + 1, lid_h - 0.2])
            rotate([0, 0, 0])
            linear_extrude(0.2) text("1", size = 4, halign = "center");
        translate([led_pos[0] - 1, led_pos[1] - 1, lid_h - 0.2])
            linear_extrude(0.2) text("LED", size = 3, halign = "center");
    }
}

module exploded() {
    // Bottom half shifted down
    translate([0, 0, -12]) bottom();

    // Top half shifted up
    translate([0, 0, 12]) lid();
}

module assembly() {
    bottom();
    translate([0, 0, bottom_h]) lid();
}

// ---- Part selection ----
if (part == "bottom") {
    bottom();
} else {
    if (part == "top") {
        lid();
    } else {
        if (part == "exploded") {
            exploded();
        } else {
            assembly();
        }
    }
}
