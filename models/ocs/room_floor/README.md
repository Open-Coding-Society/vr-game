# room_floor: room kit, floor module

- **Files:**
  - `room_floor.glb` (visual only)
  - `room_floor.blend` (source)
  - `room_floor_basecolor.png`, `room_floor_normal.png`, `room_floor_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`
- **Room kit:** `room_wall`, `room_wall_door`, `room_wall_window`, `room_floor`, `room_ceiling`, `room_wall_shelf` and `room_rack_corner` tile together in `room.tscn` (parts list: "Room: walls, floor, ceiling, shelf, rack corner", Phase 10). The modules are 2400 mm wide (4 x 600 ceiling grid), and the walls are 3000 mm tall to the ceiling-grid underside and 100 mm thick. Shared frame and presets: `tools/room_common.py`.
- **Reference:** school computer-lab interiors (web image search, Dec 1): painted block walls, rubber cove base, vinyl tile floor, a 600 mm suspended ceiling with LED panels, a wood-veneer door, and white aluminium windows. No logos or text.
- **Room size:** Main managment hasn't confirmed a size yet. Tile the modules to any multiple of 2.4 m.
- **Build:** A 2400 x 2400 mm floor surface (one face, so the whole texture goes to the walkable top) at y = 0; the collision box is 20 mm deep. It is grey speckled vinyl in 600 mm tiles; the seams are painted 3 mm dark lines.
- **Frame:** the origin is the top-surface corner. Modules tile along glTF +X and −Z.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
- **Pieces:** `room_floor_slab`.
- **Snap empties** (glTF mm):

| Empty | Position | Use |
|---|---|---|
| `snap_next_x` | (2400, 0, 0) | Next module along +X |
| `snap_next_y` | (0, 0, -2400) | Next module along −Z |

- **Test assembly (Dec 1):** a 4.8 x 4.8 m corner: 4 floors, 4 ceilings, back walls (plain + window), side walls (plain + door), the shelf, and the rack corner with `server_rack`, `server` (U2) and `patch_panel` (U12). Only resting / contact pairs; nothing intersects.
- **Tris:** 2
