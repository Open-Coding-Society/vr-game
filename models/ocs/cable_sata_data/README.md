# cable_sata_data: SATA 7-pin data cable (drive to motherboard), the classroom's red cable

A two-ended cable for Phase 2's `cable.gd`. Each end plug is its own piece, so the game can move each plug to its socket and redraw the cable between them. Generic and original: no brand marks.

- **Files:**
  - `cable_sata_data.glb` (visual only)
  - `cable_sata_data.blend` (source)
  - `cable_sata_data_basecolor.png`, `cable_sata_data_normal.png`, `cable_sata_data_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. Shared helpers: `tools/build_cable.py` and `tools/cable_mats.py`.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
- **Ends:**
  - `end_a` goes to the drive's data socket (`snap_sata_data` on the storage models).
  - `end_b` goes to the motherboard SATA port (`snap_sata_1` ... `_6`).
- **Connectors:** Straight SATA female plug on both ends: 14.0 x 5.6 mm sleeve, kept 5.6 mm thick so plugs on the board's stacked ports (5.8 mm pitch) don't touch. L-key slot for the 10.4 mm blade, leg at the +Y end, as on the drives. Recessed nickel latch clip.
- **Cable:** Flat 7-conductor red jacket, about 8 x 2 mm.
- **Default pose:** both plugs upright, 300 mm apart along glTF +X, with the cable arching between them.
- **Origin:** `end_a`'s mating reference. Every end piece has its origin on its own mating reference, with local +Y (glTF) pointing out of the socket along the cable.
- **Nodes:** `cable_sata_data` (root), with these pieces:
  - `cable_sata_data_end_a`
  - `cable_sata_data_end_b`
  - `cable_sata_data_wire` (the default routing; the game can replace or bend it between `snap_wire_a` and `snap_wire_b`)
- **Snap empties** (glTF mm, relative to the root):

| Empty | Position | Use |
|---|---|---|
| `snap_end_a` | (0, 0, 0) | end_a mating reference; local +Y = wire direction. Put it on the socket / jack snap. |
| `snap_end_b` | (300.0, 0, 0) | end_b mating reference; local +Y = wire direction. |
| `snap_wire_a` | (0, 19.5, 0) | Where the cable leaves end_a (local +Z along the wire), for a spline. |
| `snap_wire_b` | (300.0, 19.5, 0) | Where the cable leaves end_b. |

- **Tris:** 2,828 total.
  - end_a 196
  - end_b 196
  - cable 2436
- **Collision:** a `cable_sata_data-col` box is kept in the `.blend` only.
- **Material:** one material (`cable_sata_data`), PBR, opaque, single-sided.
- **References:** SATA connector data (Molex SATA catalog; a latching data plug listed at 14.0 x 6.0 mm), the TIA-968 / FCC 8P8C plug, and patch-cable product photos (ICC, FS.com). Classroom: red SATA data, black SATA power.
- **Credits:** all geometry and textures are original and procedural. No third-party assets or logos.
