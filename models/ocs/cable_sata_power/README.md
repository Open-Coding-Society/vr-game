# cable_sata_power: SATA power cable (modular PSU peripheral socket to drive)

A two-ended cable for Phase 2's `cable.gd`. Each end plug is its own piece, so the game can move each plug to its socket and redraw the cable between them. Generic and original: no brand marks.

- **Files:**
  - `cable_sata_power.glb` (visual only)
  - `cable_sata_power.blend` (source)
  - `cable_sata_power_basecolor.png`, `cable_sata_power_normal.png`, `cable_sata_power_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. Shared helpers: `tools/build_cable.py` and `tools/cable_mats.py`.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
- **Ends:**
  - `end_a` goes to the PSU peripheral 6-pin socket (`snap_periph_N`).
  - `end_b` goes to the drive's SATA power socket (`snap_sata_power`).
- **Connectors:** PSU end: Mini-Fit Jr 2 x 3 (latch on the socket's +X side). Drive end: SATA 15-pin power plug, 24.7 x 5.6 mm, L-key slot for the 22.9 mm blade (leg at the -Y end, as on the drives), with a rear cap over the wire entries.
- **Cable:** 5 x 18 AWG wires, all black as on modular PSU cables (12 V, GND, 5 V, GND, 3.3 V).
- **Default pose:** both plugs upright, 250 mm apart along glTF +X, with the cable arching between them.
- **Origin:** `end_a`'s mating reference. Every end piece has its origin on its own mating reference, with local +Y (glTF) pointing out of the socket along the cable.
- **Nodes:** `cable_sata_power` (root), with these pieces:
  - `cable_sata_power_end_a`
  - `cable_sata_power_end_b`
  - `cable_sata_power_wire` (the default routing; the game can replace or bend it between `snap_wire_a` and `snap_wire_b`)
- **Snap empties** (glTF mm, relative to the root):

| Empty | Position | Use |
|---|---|---|
| `snap_end_a` | (0, 0, 0) | end_a mating reference; local +Y = wire direction. Put it on the socket / jack snap. |
| `snap_end_b` | (250.0, 0, 0) | end_b mating reference; local +Y = wire direction. |
| `snap_wire_a` | (0, 12.0, 0) | Where the cable leaves end_a (local +Z along the wire), for a spline. |
| `snap_wire_b` | (250.0, 15.5, 0) | Where the cable leaves end_b. |

- **Tris:** 2,288 total.
  - end_a 204
  - end_b 136
  - cable 1948
- **Collision:** a `cable_sata_power-col` box is kept in the `.blend` only.
- **Material:** one material (`cable_sata_power`), PBR, opaque, single-sided.
- **References:** SATA connector data (Molex SATA catalog; a latching data plug listed at 14.0 x 6.0 mm), the TIA-968 / FCC 8P8C plug, and patch-cable product photos (ICC, FS.com). Classroom: red SATA data, black SATA power.
- **Credits:** all geometry and textures are original and procedural. No third-party assets or logos.
