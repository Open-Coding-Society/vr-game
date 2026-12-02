# cable_cpu_8pin: EPS12V 8-pin CPU power cable (modular PSU to motherboard)

A two-ended cable for Phase 2's `cable.gd`. Each end plug is its own piece, so the game can move each plug to its socket and redraw the wire between them. Generic and original: no brand marks.

- **Files:**
  - `cable_cpu_8pin.glb` (visual only)
  - `cable_cpu_8pin.blend` (source)
  - `cable_cpu_8pin_basecolor.png`, `cable_cpu_8pin_normal.png`, `cable_cpu_8pin_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. Shared helpers: `tools/build_cable.py` (geometry, ribbon UVs) and `tools/cable_mats.py` (materials).
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
- **Ends:**
  - `end_a` plugs into the PSU CPU socket (`snap_cpu_1` / `snap_cpu_2`).
  - `end_b` plugs into the motherboard EPS header (`snap_cpu_8pin` / `snap_cpu_8pin_2`), 4+4 split plug.
- **Connectors:** Mini-Fit Jr 2 x 4 (18.0 x 9.6 mm); board end split 4+4, latch on one half. Each plug's latch arm has a hook lip that clicks under the board / GPU latch ramp.
  - On the PSU end it rests on top of the ramp, because the PSU models' ramps sit flush on the PSU face.
- **Wires:** 8 x 18 AWG: pins 1-4 GND (black), 5-8 +12 V (yellow).
  - They are modelled as a flat ribbon that fans out to the 4.2 mm pin pitch at each plug.
  - The texture shows each wire's colour and a groove between wires.
- **Default pose:**
  - Both plugs stand upright, mating face down, 260 mm apart along glTF +X.
  - The ribbon arches between them.
- **Origin:** `end_a`'s mating-face centre. Every end piece has its origin on its own mating face, with local +Y (glTF) pointing out of the socket along the wires.
- **Nodes:** `cable_cpu_8pin` (root), with these pieces:
  - `cable_cpu_8pin_end_a`
  - `cable_cpu_8pin_end_b`
  - `cable_cpu_8pin_wire` (the default routing; the game can replace or bend it between `snap_wire_a` and `snap_wire_b`)
- **Snap empties** (glTF mm, relative to the root):

| Empty | Position | Use |
|---|---|---|
| `snap_end_a` | (0, 0, 0) | end_a mating-face centre; local +Y = wire direction. Put it on the PSU socket snap. |
| `snap_end_b` | (260.0, 0, 0) | end_b mating-face centre; local +Y = wire direction. Put it on the board/GPU snap. |
| `snap_wire_a` | (0, 12.0, 0) | Where the bundle leaves end_a (local +Z along the wire), for a spline. |
| `snap_wire_b` | (260.0, 12.0, 0) | Where the bundle leaves end_b. |

- **Tris:** 2,564 total.
  - end_a 244
  - end_b 280
  - wire 2040
- **Collision:** a `cable_cpu_8pin-col` box is kept in the `.blend` only.
- **Material:** one material (`cable_cpu_8pin`), PBR, opaque, single-sided.
- **References:** Molex Mini-Fit Jr 5557 data (4.2 mm pitch; RS 39-01-2240 24-way housing 51.6 x 15.1 mm), the ATX12V pinout, and photos of modular PSU cables (Corsair, Seasonic). Classroom rig: yellow/black PCIe wiring.
- **Credits:** all geometry and textures are original and procedural. No third-party assets or logos.
