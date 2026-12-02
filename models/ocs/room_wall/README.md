# room_wall: room kit, plain wall module

- **Files:**
  - `room_wall.glb` (visual only)
  - `room_wall.blend` (source)
  - `room_wall_basecolor.png`, `room_wall_normal.png`, `room_wall_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`
- **Room kit:** `room_wall`, `room_wall_door`, `room_wall_window`, `room_floor`, `room_ceiling`, `room_wall_shelf` and `room_rack_corner` tile together in `room.tscn` (parts list: "Room: walls, floor, ceiling, shelf, rack corner", Phase 10). The modules are 2400 mm wide (4 x 600 ceiling grid), and the walls are 3000 mm tall to the ceiling-grid underside and 100 mm thick. Shared frame and presets: `tools/room_common.py`.
- **Reference:** school computer-lab interiors (web image search, Dec 1): painted block walls, rubber cove base, vinyl tile floor, a 600 mm suspended ceiling with LED panels, a wood-veneer door, and white aluminium windows. No logos or text.
- **Room size:** Main managment hasn't confirmed a size yet. Tile the modules to any multiple of 2.4 m.
- **Build:** A painted off-white wall, 2400 x 3000 x 100 mm, with a 100 mm grey rubber cove base.
- **Frame:** the origin is the room-side bottom-left corner. The wall runs along glTF +X, the room side faces glTF +Z, and the wall is 100 mm thick toward glTF −Z. Put the next module's origin on `snap_next`. For a side wall, turn the module 90° about Y.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
- **Pieces:** `room_wall_base`, `room_wall_wall`.
- **Snap empties** (glTF mm):

| Empty | Position | Use |
|---|---|---|
| `snap_jack` | (1200, 300, 0) | Suggested `net_wall_jack` position (300 mm up) |
| `snap_next` | (2400, 0, 0) | Next module origin |
| `snap_shelf` | (1200, 1500, 0) | Suggested `room_wall_shelf` `snap_wall` (1500 mm up) |

- **Test assembly (Dec 1):** a 4.8 x 4.8 m corner: 4 floors, 4 ceilings, back walls (plain + window), side walls (plain + door), the shelf, and the rack corner with `server_rack`, `server` (U2) and `patch_panel` (U12). Only resting / contact pairs; nothing intersects.
- **Tris:** 36
