# room_wall_shelf: room kit, wall shelf

- **Files:**
  - `room_wall_shelf.glb` (visual only)
  - `room_wall_shelf.blend` (source)
  - `room_wall_shelf_basecolor.png`, `room_wall_shelf_normal.png`, `room_wall_shelf_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`
- **Room kit:** `room_wall`, `room_wall_door`, `room_wall_window`, `room_floor`, `room_ceiling`, `room_wall_shelf` and `room_rack_corner` tile together in `room.tscn` (parts list: "Room: walls, floor, ceiling, shelf, rack corner", Phase 10). The modules are 2400 mm wide (4 x 600 ceiling grid), and the walls are 3000 mm tall to the ceiling-grid underside and 100 mm thick. Shared frame and presets: `tools/room_common.py`.
- **Reference:** school computer-lab interiors (web image search, Dec 1): painted block walls, rubber cove base, vinyl tile floor, a 600 mm suspended ceiling with LED panels, a wood-veneer door, and white aluminium windows. No logos or text.
- **Room size:** Main managment hasn't confirmed a size yet. Tile the modules to any multiple of 2.4 m.
- **Build:** A white melamine board, 900 x 250 x 25 mm, on two galvanised steel L-brackets (200 mm wall leg, 230 mm arm, diagonal brace) with screw heads.
- **Frame:** the origin is `snap_wall`: on the wall face at the board's underside, centred. The shelf sticks out toward glTF +Z, into the room. Put it on a `room_wall` `snap_shelf`.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
- **Pieces:** `room_wall_shelf_board`, `room_wall_shelf_brackets`.
- **Snap empties** (glTF mm):

| Empty | Position | Use |
|---|---|---|
| `snap_top_1` | (-300, 25, 125) | Item spot on the board |
| `snap_top_2` | (0, 25, 125) | Item spot |
| `snap_top_3` | (300, 25, 125) | Item spot |
| `snap_wall` | (0, 0, 0) | Wall mount point |

- **Test assembly (Dec 1):** a 4.8 x 4.8 m corner: 4 floors, 4 ceilings, back walls (plain + window), side walls (plain + door), the shelf, and the rack corner with `server_rack`, `server` (U2) and `patch_panel` (U12). Only resting / contact pairs; nothing intersects.
- **Tris:** 764
