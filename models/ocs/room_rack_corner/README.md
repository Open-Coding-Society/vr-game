# room_rack_corner: room kit, rack corner

- **Files:**
  - `room_rack_corner.glb` (visual only)
  - `room_rack_corner.blend` (source)
  - `room_rack_corner_basecolor.png`, `room_rack_corner_normal.png`, `room_rack_corner_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`
- **Room kit:** `room_wall`, `room_wall_door`, `room_wall_window`, `room_floor`, `room_ceiling`, `room_wall_shelf` and `room_rack_corner` tile together in `room.tscn` (parts list: "Room: walls, floor, ceiling, shelf, rack corner", Phase 10). The modules are 2400 mm wide (4 x 600 ceiling grid), and the walls are 3000 mm tall to the ceiling-grid underside and 100 mm thick. Shared frame and presets: `tools/room_common.py`.
- **Reference:** school computer-lab interiors (web image search, Dec 1): painted block walls, rubber cove base, vinyl tile floor, a 600 mm suspended ceiling with LED panels, a wood-veneer door, and white aluminium windows. No logos or text.
- **Room size:** Main managment hasn't confirmed a size yet. Tile the modules to any multiple of 2.4 m.
- **Build:** A 1200 x 1200 x 4 mm grey anti-static floor mat in the corner, 20 mm off both walls so it clears the cove base. Above it, a 2400 mm galvanised cable-ladder tray (300 mm wide, 50 mm side rails, rungs every 300 mm) on three wall brackets at 2400 mm, running along the back wall above the rack.
- **Frame:** the same corner as a back `room_wall` at the origin plus a side wall along glTF +Z. The back wall face is at z = 0, the side wall face at x = 0, the room is toward +X / +Z, and the floor is at y = 0.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
- **Pieces:** `room_rack_corner_brackets`, `room_rack_corner_mat`, `room_rack_corner_tray`.
- **Snap empties** (glTF mm):

| Empty | Position | Use |
|---|---|---|
| `snap_rack` | (620, 4, 640) | `server_rack` origin goes here, with no rotation. The rack stands on the mat with its rear tube 20 mm off the wall |
| `snap_tray` | (1200, 2403, 170) | Tray floor centre (lay cables here) |

- **Test assembly (Dec 1):** a 4.8 x 4.8 m corner: 4 floors, 4 ceilings, back walls (plain + window), side walls (plain + door), the shelf, and the rack corner with `server_rack`, `server` (U2) and `patch_panel` (U12). Only resting / contact pairs; nothing intersects.
- **Tris:** 868
