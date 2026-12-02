# desk: ESD electronics workbench (adjustable height, anti-static mat, monitor riser)

- **Files:**
  - `desk.glb` (visual only)
  - `desk.blend` (source)
  - `desk_basecolor.png`, `desk_normal.png`, `desk_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. Shared: `tools/geo_helpers.py`, `tools/simple_mats.py`.
- **Replaces:** the third-party `models/desk/metal_office_desk_1k.gltf` (parts list section 7, Phase 10).
- **References:** common ESD workbenches (Treston TPH / RS PRO class): 1500 mm wide, 650–1100 mm height range. The model is generic, with no logos.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
  - Worktop: 1500 x 750 x 25 mm, light-grey ESD laminate with a dark edge band.
  - Frame: light-grey steel T-legs on 700 mm foot bars with levelling feet. A rear stretcher sits behind the legs at 560–600 mm, above knee height.
  - Mat: 1200 x 600 x 2 mm blue-grey ESD mat with a 10 mm ground stud at the back right.
  - Monitor riser: 600 x 250 x 110 mm, black. It stands on the mat at the back.
- **Origin:** the floor, at the centre of the footprint.
- **Facing:** the user side faces glTF +Z.
- **Adjustable height (Phase 10):**
  - `desk_base` is fixed: feet, outer leg tubes, collars and knobs, stretcher.
  - `desk_top` moves: worktop, under-frame, inner leg tubes. It carries `desk_mat`, `desk_ground`, `desk_riser` and all work snaps as children.
  - To set the height, move `desk_top` along local Y from −20 mm (worktop at 720) to +360 mm (worktop at 1100). The default is 0, which is 740 mm.
  - The inner tubes stay at least 165 mm inside the outer tubes, and nothing reaches the feet or floor across the range.
- **Snap empties** (glTF mm, at the default height). The ones marked "child of desk_top" move with the height.

| Empty | Position | Use |
|---|---|---|
| `snap_worktop` | (0, 740, 0) | Worktop top, centre (child of desk_top) |
| `snap_mat` | (0, 742, 35) | Mat top, centre: the build area (child of desk_top) |
| `snap_case` | (−380, 742, 80) | PC case / build spot, left side of the mat (child of desk_top) |
| `snap_tools` | (450, 742, −150) | Tool layout spot, right of the riser (child of desk_top) |
| `snap_monitor` | (0, 852, −220) | Riser top, centre: monitor base (child of desk_top) |
| `snap_ground` | (570, 747, −235) | ESD mat stud: the wrist strap cord's clip (child of desk_top) |
| `snap_rack` | (0, 740, −360) | Rear edge of the worktop: tool rack uprights (child of desk_top) |
| `snap_shelf` | (0, 1300, −225) | Parts shelf on the tool_rack brackets, above a 24-inch monitor on the riser (child of desk_top) |
| `snap_height` | (0, 740, 0) | On the root: the default worktop height reference |

- **Tris:** 832
- **Collision:** none exported. In Godot, use one box for the base legs and one box parented to `desk_top`.
