# tool_rack: pegboard tool rack for the workbench (one place per section 5 tool)

- **Files:**
  - `tool_rack.glb` (visual only)
  - `tool_rack.blend` (source)
  - `tool_rack_basecolor.png`, `tool_rack_normal.png`, `tool_rack_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - `tool_rack_pegboard_tile.png`: the hole tile (see Pegboard holes)
  - previews
  - `src_scripts/`. Shared: `tools/geo_helpers.py`, `tools/simple_mats.py`.
- **What it is:** a generic steel pegboard (25.4 mm hole grid) of 1350 x 875 mm between two 30 x 30 light-grey uprights that clamp onto the desk's rear edge.
  - Each clamp has a rear jaw, a lower jaw under the 25 mm worktop, and an upward clamp screw with a T-knob.
  - The middle (|x| < 330 mm) is kept clear, low down for the monitor on the desk riser and higher up for the parts shelf.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
- **Origin:** the bottom centre of the uprights, which is the worktop top. Put it on the `desk` model's `snap_rack`, with no offset.
- **Facing:** the front faces glTF +Z, toward the user.
- **Pieces:** `tool_rack_frame`, `tool_rack_board`, `tool_rack_pegs`, `tool_rack_brackets` (the two parts-shelf brackets at x = ±330).
- **Pegs:**
  - Every tool rests on a pair of 6 mm zinc J-pegs that sit in the hole grid and hook through the board.
  - The peg heights were measured from each tool's own glb by ray cast:
    - The tool's low point rests on one peg, with a 0.3 mm contact gap.
    - The other peg has a saddle up to the tool, so round tools can't roll or tip.
- **Placing a tool:** put the tool's root on its `snap_tool_<name>` with no extra offset. It then sits on its pegs, about 5 mm in front of the board.
  - Fit test (Dec 1): all 10 finished tool glbs were placed on their snaps. There is no overlap with the rack or between tools.
- **Snap empties** (glTF mm, relative to the root):

| Empty | Position | Rotation (quaternion x, y, z, w) | Tool |
|---|---|---|---|
| `snap_tool_snips` | (−450.3, 175.3, 26.2) | (0.707, 0, 0, 0.707) | tool_snips |
| `snap_tool_paste_syringe` | (−555.0, 237.0, 26.5) | (0, 0, −0.707, 0.707) | tool_paste_syringe |
| `snap_tool_flashlight` | (−433.5, 348.3, 36.0) | (0, 0.707, 0, 0.707) | tool_flashlight |
| `snap_tool_screwdriver` | (−612.0, 425.1, 36.0) | (0, 0, −0.707, 0.707) | tool_screwdriver |
| `snap_tool_multimeter` | (−551.5, 628.3, 20.2) | (0.707, 0, 0, 0.707) | tool_multimeter |
| `snap_tool_cable_ties` | (415.0, 158.1, 40.5) | (0.707, 0, 0, 0.707) | tool_cable_ties |
| `snap_tool_wrist_strap` | (416.6, 311.1, 32.5) | (0.707, 0, 0, 0.707) | tool_wrist_strap |
| `snap_tool_crimper` | (541.4, 445.2, 32.0) | identity | tool_crimper |
| `snap_tool_cable_tester` | (400.5, 591.7, 20.0) | (0.707, 0, 0, 0.707) | tool_cable_tester |
| `snap_tool_label_maker` | (590.0, 638.7, 20.0) | (0.707, 0, 0, 0.707) | tool_label_maker |
| `snap_shelf` | (0, 560, 135) | identity | Parts shelf on the two brackets. It is the same point as the desk's `snap_shelf`. |
| `snap_desk` | (0, 0, 0) | identity | The rack origin (equals desk `snap_rack`) |

- **Reach:** the hand tools are 140–450 mm above the worktop on the left and right; the meters are at 500–700. The top of the label maker is about 1.55 m from the floor at the default desk height.
  - The board is about 720 mm behind the desk's front edge. Seated players need distance-grab (Godot) to reach it; standing players can reach the lower rows.
- **Pegboard holes:** the atlas paints the board plain, because 7 mm holes would shimmer at 1024. In Godot, give `tool_rack_board` a material with these settings:
  - albedo texture `tool_rack_pegboard_tile.png`, mipmaps and anisotropic filtering on
  - `uv1_triplanar` on, in object space
  - `uv1_scale` = (39.37, 39.37, 39.37), which is one cell per 25.4 mm
  - `uv1_offset` = (0.5, 0.5, 0.5)
  - Holes then sit at whole multiples of 25.4 mm from the rack origin, which is where the pegs are.
- **Tris:** 3,324
- **Collision:** none exported. Use one thin box for the board in Godot, plus boxes for the uprights.
