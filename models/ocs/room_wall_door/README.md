# room_wall_door: room kit, wall module with a door

- **Files:**
  - `room_wall_door.glb` (visual only)
  - `room_wall_door.blend` (source)
  - `room_wall_door_basecolor.png`, `room_wall_door_normal.png`, `room_wall_door_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`
- **Room kit:** `room_wall`, `room_wall_door`, `room_wall_window`, `room_floor`, `room_ceiling`, `room_wall_shelf` and `room_rack_corner` tile together in `room.tscn` (parts list: "Room: walls, floor, ceiling, shelf, rack corner", Phase 10). The modules are 2400 mm wide (4 x 600 ceiling grid), and the walls are 3000 mm tall to the ceiling-grid underside and 100 mm thick. Shared frame and presets: `tools/room_common.py`.
- **Reference:** school computer-lab interiors (web image search, Dec 1): painted block walls, rubber cove base, vinyl tile floor, a 600 mm suspended ceiling with LED panels, a wood-veneer door, and white aluminium windows. No logos or text.
- **Room size:** Main managment hasn't confirmed a size yet. Tile the modules to any multiple of 2.4 m.
- **Build:** A 1000 x 2150 mm opening with a painted 40 mm jamb lining, 70 mm architraves on both sides and door stops. The leaf is wood veneer, 916 x 2090 x 40 mm, with satin-steel lever handles at 1000 mm on both sides. `room_wall_door_leaf` and `room_wall_door_handles` have their origin on the hinge axis, so rotate both together about local glTF Y (0 to −100°) to open the door into the room.
- **Frame:** the origin is the room-side bottom-left corner. The wall runs along glTF +X, the room side faces glTF +Z, and the wall is 100 mm thick toward glTF −Z. Put the next module's origin on `snap_next`. For a side wall, turn the module 90° about Y.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
- **Pieces:** `room_wall_door_base`, `room_wall_door_frame`, `room_wall_door_handles`, `room_wall_door_leaf`, `room_wall_door_wall`.
- **Snap empties** (glTF mm):

| Empty | Position | Use |
|---|---|---|
| `snap_handle_in` | (1528, 1000, 22) | Room-side lever (grab) |
| `snap_handle_out` | (1528, 1000, -122) | Corridor-side lever |
| `snap_hinge` | (742, 0, -30) | Hinge axis (bottom) |
| `snap_next` | (2400, 0, 0) | Next module origin |

- **Test assembly (Dec 1):** a 4.8 x 4.8 m corner: 4 floors, 4 ceilings, back walls (plain + window), side walls (plain + door), the shelf, and the rack corner with `server_rack`, `server` (U2) and `patch_panel` (U12). Only resting / contact pairs; nothing intersects.
- **Tris:** 1,224
