# room_wall_window: room kit, wall module with a window

- **Files:**
  - `room_wall_window.glb` (visual only)
  - `room_wall_window.blend` (source)
  - `room_wall_window_basecolor.png`, `room_wall_window_normal.png`, `room_wall_window_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`
- **Room kit:** `room_wall`, `room_wall_door`, `room_wall_window`, `room_floor`, `room_ceiling`, `room_wall_shelf` and `room_rack_corner` tile together in `room.tscn` (parts list: "Room: walls, floor, ceiling, shelf, rack corner", Phase 10). The modules are 2400 mm wide (4 x 600 ceiling grid), and the walls are 3000 mm tall to the ceiling-grid underside and 100 mm thick. Shared frame and presets: `tools/room_common.py`.
- **Reference:** school computer-lab interiors (web image search, Dec 1): painted block walls, rubber cove base, vinyl tile floor, a 600 mm suspended ceiling with LED panels, a wood-veneer door, and white aluminium windows. No logos or text.
- **Room size:** Main managment hasn't confirmed a size yet. Tile the modules to any multiple of 2.4 m.
- **Build:** A 1500 x 1200 mm opening at a 900 mm sill, with a white aluminium frame (60 mm profile) and a centre mullion. The two 6 mm glass panes are their own piece (`room_wall_window_glass`, tinted grey-blue), so the game can give them a transparent material. There is also a white interior sill board, 40 mm deep, in front of the wall face.
- **Frame:** the origin is the room-side bottom-left corner. The wall runs along glTF +X, the room side faces glTF +Z, and the wall is 100 mm thick toward glTF −Z. Put the next module's origin on `snap_next`. For a side wall, turn the module 90° about Y.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
- **Pieces:** `room_wall_window_base`, `room_wall_window_frame`, `room_wall_window_glass`, `room_wall_window_sill`, `room_wall_window_wall`.
- **Snap empties** (glTF mm):

| Empty | Position | Use |
|---|---|---|
| `snap_next` | (2400, 0, 0) | Next module origin |
| `snap_sill` | (1200, 900, 20) | Sill top, centre |

- **Test assembly (Dec 1):** a 4.8 x 4.8 m corner: 4 floors, 4 ceilings, back walls (plain + window), side walls (plain + door), the shelf, and the rack corner with `server_rack`, `server` (U2) and `patch_panel` (U12). Only resting / contact pairs; nothing intersects.
- **Tris:** 360
