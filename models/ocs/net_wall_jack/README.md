# net_wall_jack: Ethernet wall jack (single-gang plate, one RJ45 keystone)

- **Files:**
  - `net_wall_jack.glb` (visual only)
  - `net_wall_jack.blend` (source)
  - `net_wall_jack_basecolor.png`, `net_wall_jack_normal.png`, `net_wall_jack_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. Shared: `tools/geo_helpers.py`, `tools/net_helpers.py` (the RJ45 jack shared with `net_switch` / `tool_cable_tester`), `tools/simple_mats.py`.
- **Use:** parts list section 7. Act 1 "Connect to the network", and Act 4 (`scenes/network/devices/wall_jack.tscn`).
- **Build:** a generic US single-gang wall plate.
  - Satin white plate, 70 x 114.3 x 6 mm, with a bevelled edge and two slotted pan-head screws at the standard 83.3 mm spacing.
  - One almond keystone RJ45 jack, centred between the screws and flush with the plate front, with the latch down.
  - The jack is open 16.5 mm deep with 8 gold contact springs, so `cable_ethernet`'s plug fits. The keystone body runs 25 mm into the wall, so cut or hide the wall behind it.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
- **Origin:** the wall surface, at the centre of the plate.
- **Facing:** the front (room side) faces glTF +Z.
- **Snap empties** (glTF mm, relative to the root):

| Empty | Position | Use |
|---|---|---|
| `snap_port_1` | (0, −1.0, 6.0) | Jack face: local +Y (glTF) out of the jack, latch side down. Put `cable_ethernet`'s `snap_end_a` / `_b` here. Fit test (Dec 1): only the designed spring contact. |
| `snap_wall` | (0, 0, 0) | Wall surface; mount the plate here. |

- **Tris:** 468
