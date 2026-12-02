# cable_front_panel: the case's front-panel cable

- **Files:**
  - `cable_front_panel.glb` (visual only)
  - `cable_front_panel.blend` (source)
  - `cable_front_panel_basecolor.png`, `cable_front_panel_normal.png`, `cable_front_panel_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. Shared: `tools/build_cable.py` (new `dupont` 2.54 mm housing) and `tools/cable_mats.py`.
- **Use:** parts list "Front-panel connectors". The player pushes the case's power-switch / reset / LED lead onto the motherboard's F_PANEL header.
- **Build:**
  - Thin coloured wires (white, black, red, green, blue; two rows of 1.0 mm wires).
  - The wires end in one combined 2x5 2.54 mm-pitch female block, 12.9 x 5.3 x 14 mm, with one keyed position (no hole). It is shown as one block, as on cases and adapters that combine the pairs. The pin count is generic.
  - `end_a` is the rubber grommet where the lead leaves the case.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
- **Pieces:** `cable_front_panel_end_a` (case grommet), `cable_front_panel_end_b` (2x5 block), `cable_front_panel_wire` (default routing; `cable.gd` redraws it).
- **Snaps:** `snap_end_a`, `snap_end_b`, `snap_wire_a`, `snap_wire_b` (cable convention: origin = mating face, local glTF +Y = the way the wires leave).
- **Placement** (glTF mm):

| End | Target | Position | Rotation |
|---|---|---|---|
| `snap_end_b` | `board_starter` F_PANEL header top | (88, 10.3, −147) | none (long axis along board X) |
| `snap_end_b` | `board_mid` | (−110, 10.3, −147) | none |
| `snap_end_b` | `board_high` | (−109.25, 10.3, −147) | none |
| `snap_end_a` | `case` / `pc_tower` | `snap_fp_header` + (−5, 0, 0) | none |

  - The boards' headers are solid 8.5 mm blocks, so the plug sits on top of them, 0.2 mm above.
  - At `snap_fp_header` itself the grommet would cut into the motherboard tray wall, so it goes 5 mm toward the board side.
- **Fit test (Dec 1):** clean (no contact) at all four positions above.
- **Tris:** 2,444
