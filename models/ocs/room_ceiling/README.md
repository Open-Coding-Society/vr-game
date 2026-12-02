# room_ceiling: room kit, suspended-ceiling module

- **Files:**
  - `room_ceiling.glb` (visual only)
  - `room_ceiling.blend` (source)
  - `room_ceiling_basecolor.png`, `room_ceiling_normal.png`, `room_ceiling_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`
- **Room kit:** `room_wall`, `room_wall_door`, `room_wall_window`, `room_floor`, `room_ceiling`, `room_wall_shelf` and `room_rack_corner` tile together in `room.tscn` (parts list: "Room: walls, floor, ceiling, shelf, rack corner", Phase 10). The modules are 2400 mm wide (4 x 600 ceiling grid), and the walls are 3000 mm tall to the ceiling-grid underside and 100 mm thick. Shared frame and presets: `tools/room_common.py`.
- **Reference:** school computer-lab interiors (web image search, Dec 1): painted block walls, rubber cove base, vinyl tile floor, a 600 mm suspended ceiling with LED panels, a wood-veneer door, and white aluminium windows. No logos or text.
- **Room size:** Main managment hasn't confirmed a size yet. Tile the modules to any multiple of 2.4 m.
- **Build:** A 2400 x 2400 mm module on a 600 mm grid of white T-bars (24 mm face, 8 mm drop). The module edges use half bars, so tiled modules form full bars. Textured mineral tiles sit on the grid, plus two flush 600 x 600 LED panels in diagonal cells. Put lights at `snap_light_N`.
- **Frame:** the origin is the corner of the grid's underside. Place it at y = 3000 mm (the wall height). The ceiling faces down, and modules tile along glTF +X and −Z.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
- **Pieces:** `room_ceiling_grid`, `room_ceiling_led`, `room_ceiling_tiles`.
- **Snap empties** (glTF mm):

| Empty | Position | Use |
|---|---|---|
| `snap_light_1` | (900, 6, -900) | LED panel centre (put a light here) |
| `snap_light_2` | (1500, 6, -1500) | LED panel centre |
| `snap_next_x` | (2400, 0, 0) | Next module along +X |
| `snap_next_y` | (0, 0, -2400) | Next module along −Z |

- **Test assembly (Dec 1):** a 4.8 x 4.8 m corner: 4 floors, 4 ceilings, back walls (plain + window), side walls (plain + door), the shelf, and the rack corner with `server_rack`, `server` (U2) and `patch_panel` (U12). Only resting / contact pairs; nothing intersects.
- **Tris:** 492
