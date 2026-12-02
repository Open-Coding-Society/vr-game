# parts_shelf: freestanding parts shelf for Build-your-own-PC (Starter / Mid / High tiers)

- **Files:**
  - `parts_shelf.glb` (visual only)
  - `parts_shelf.blend` (source)
  - `parts_shelf_basecolor.png`, `parts_shelf_normal.png`, `parts_shelf_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. Shared: `tools/geo_helpers.py`, `tools/simple_mats.py`.
- **Replaces:** the flat placeholder boards in `scenes/build_pc/parts_shelf.tscn`, which has rows High / Mid / Starter, each with CPU, RAM (2 sticks), Storage, GPU and PSU.
- **What it is:** a generic boltless steel shelving unit, 1200 W x 300 D x 1500 H mm, after common sizes.
  - Four 40x40x2 mm anthracite angle posts on foot plates, with wall-anchor brackets on the two rear posts.
  - Shelves at 150 (base), 720 (Starter), 990 (Mid), 1260 (High) and 1500 mm (top). Each shelf is a 12 mm melamine board on 40 mm steel beams.
  - Every tier has at least about 100 mm of hand room above its tallest part.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
- **Origin:** the floor, at the centre of the footprint.
- **Facing:** the front faces glTF +Z.
- **Pieces:** `parts_shelf_frame`, `parts_shelf_boards`, `parts_shelf_foam` (charcoal ESD foam: RAM cradles with two slots and CPU trays), `parts_shelf_labels` (three white 180 x 34 x 0.5 mm label plates).
- **Physics:** make it a StaticBody. The unit is tall and shallow; in real life it would be wall-anchored, so it must never be a RigidBody.
- **Placing parts:** put each part's root on its snap with no extra offset.
  - CPU, storage and PSU sit as modelled, with the CPU on a 15 mm foam tray.
  - RAM sticks stand upright, 7 mm deep in the foam slots.
  - GPUs lie flat with the cooler up. The starter card's hybrid radiator lies beside it.
  - Fit test (Dec 1): all 18 part glbs were placed. There is no overlap with the shelf or between parts, and every part rests 0.3 mm above its support.
- **Snap empties** (glTF mm, relative to the root). The rotation is a quaternion (x, y, z, w); identity is (0, 0, 0, 1).

| Tier | CPU | RAM a / b | Storage | GPU (rot −90° about X) | PSU |
|---|---|---|---|---|---|
| Starter | (−520.1, 735.3, 106.3) | (−402.7, 727.3, 107.0) / (…, 83.0) | (−304.1, 720.3, 90.1) | (257.2, 797.3, 117.0) | (463.9, 720.3, 120.8) |
| Mid | (−462.3, 1005.3, 105.0) | (−287.9, 997.3, 107.0) / (…, 83.0) | (−133.5, 990.3, 114.0) | (144.1, 1028.5, 117.0) | (407.3, 990.3, 120.8) |
| High | (−479.8, 1275.3, 105.0) | (−322.9, 1267.3, 107.0) / (…, 83.0) | (−186.0, 1260.9, 113.0) | (179.1, 1297.1, 117.0) | (424.8, 1260.3, 120.8) |

  - Names: `snap_<tier>_cpu`, `snap_<tier>_ram_a`, `snap_<tier>_ram_b`, `snap_<tier>_storage`, `snap_<tier>_gpu`, `snap_<tier>_psu`. The GPU snaps are rotated (−0.707, 0, 0, 0.707); all others are identity.
  - `snap_label_<tier>` sits 0.1 mm in front of the white label plate at the left of each tier's front beam, with local +Y facing out. Put the tier Label3D there. The plate is 180 x 34 mm.
  - `snap_floor` is at (0, 0, 0).
- **Placement in the room:** stand it beside the desk (for example to its right), with its front facing the player. The two brackets on `tool_rack` can still carry an optional small shelf at `snap_shelf`.
- **Tris:** 852
