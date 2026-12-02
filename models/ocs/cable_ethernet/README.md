# cable_ethernet: Cat6 Ethernet patch cable, RJ45 on both ends

A two-ended cable for Phase 2's `cable.gd`. Each end plug is its own piece, so the game can move each plug to its socket and redraw the cable between them. Generic and original: no brand marks.

- **Files:**
  - `cable_ethernet.glb` (visual only)
  - `cable_ethernet.blend` (source)
  - `cable_ethernet_basecolor.png`, `cable_ethernet_normal.png`, `cable_ethernet_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. Shared helpers: `tools/build_cable.py` and `tools/cable_mats.py`.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
- **Ends:**
  - `end_a` goes to the RJ45 jack (switch / router / Mac mini / wall-jack models put `snap_port_N` on the jack face).
  - `end_b` goes to the RJ45 jack.
- **Connectors:** RJ45 (8P8C) per TIA-968: 11.7 mm wide, 5.9 mm body, about 21 mm long, sloped latch with catch shoulders and thumb tab on +Y, 8 gold contacts at 1.02 mm pitch on -Y. The origin is the jack-face plane when fully inserted (14 mm of the nose is inside the jack). The clear body is opaque, with the T568B wire colours painted inside. Moulded blue boot.
- **Cable:** 6.0 mm round blue Cat6 jacket.
- **Default pose:** both plugs upright, 400 mm apart along glTF +X, with the cable arching between them.
- **Origin:** `end_a`'s mating reference. Every end piece has its origin on its own mating reference, with local +Y (glTF) pointing out of the socket along the cable.
- **Nodes:** `cable_ethernet` (root), with these pieces:
  - `cable_ethernet_end_a`
  - `cable_ethernet_end_b`
  - `cable_ethernet_wire` (the default routing; the game can replace or bend it between `snap_wire_a` and `snap_wire_b`)
- **Snap empties** (glTF mm, relative to the root):

| Empty | Position | Use |
|---|---|---|
| `snap_end_a` | (0, 0, 0) | end_a mating reference; local +Y = wire direction. Put it on the socket / jack snap. |
| `snap_end_b` | (400.0, 0, 0) | end_b mating reference; local +Y = wire direction. |
| `snap_wire_a` | (0, 23.5, 0) | Where the cable leaves end_a (local +Z along the wire), for a spline. |
| `snap_wire_b` | (400.0, 23.5, 0) | Where the cable leaves end_b. |

- **Tris:** 2,620 total.
  - end_a 336
  - end_b 336
  - cable 1948
- **Collision:** a `cable_ethernet-col` box is kept in the `.blend` only.
- **Material:** one material (`cable_ethernet`), PBR, opaque, single-sided.
- **References:** SATA connector data (Molex SATA catalog; a latching data plug listed at 14.0 x 6.0 mm), the TIA-968 / FCC 8P8C plug, and patch-cable product photos (ICC, FS.com). Classroom: red SATA data, black SATA power.
- **Credits:** all geometry and textures are original and procedural. No third-party assets or logos.
