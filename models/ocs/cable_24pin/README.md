# cable_24pin: ATX 24-pin main power cable (modular PSU to motherboard)

A two-ended cable for Phase 2's `cable.gd`. Each end plug is its own piece, so the game can move each plug to its socket and redraw the wire between them. Generic and original: no brand marks.

- **Files:**
  - `cable_24pin.glb` (visual only)
  - `cable_24pin.blend` (source)
  - `cable_24pin_basecolor.png`, `cable_24pin_normal.png`, `cable_24pin_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. Shared helpers: `tools/build_cable.py` (geometry, ribbon UVs) and `tools/cable_mats.py` (materials).
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
- **Ends:**
  - `end_a` plugs into the PSU modular 24-pin socket (`snap_24pin` on psu_mid / psu_high).
  - `end_b` plugs into the motherboard 24-pin header (`snap_24pin` on the boards).
- **Connectors:** Mini-Fit Jr 2 x 12 on both ends: 51.6 x 9.6 mm housings, 15.1 mm over the latch. The latch is on the board header's +X side and toward the PSU socket's top. Each plug's latch arm has a hook lip that clicks under the board / GPU latch ramp.
  - On the PSU end it rests on top of the ramp, because the PSU models' ramps sit flush on the PSU face.
- **Wires:** 24 x 18 AWG wires in the ATX12V colour code (pins 1-12 one layer, 13-24 the other): 3.3 V orange, 5 V red, 12 V yellow, GND black, PS_ON green, PWR_OK grey, 5VSB purple, -12 V blue, NC white.
  - They are modelled as a flat ribbon that fans out to the 4.2 mm pin pitch at each plug.
  - The texture shows each wire's colour and a groove between wires.
- **Default pose:**
  - Both plugs stand upright, mating face down, 320 mm apart along glTF +X.
  - The ribbon arches between them.
- **Origin:** `end_a`'s mating-face centre. Every end piece has its origin on its own mating face, with local +Y (glTF) pointing out of the socket along the wires.
- **Nodes:** `cable_24pin` (root), with these pieces:
  - `cable_24pin_end_a`
  - `cable_24pin_end_b`
  - `cable_24pin_wire` (the default routing; the game can replace or bend it between `snap_wire_a` and `snap_wire_b`)
- **Snap empties** (glTF mm, relative to the root):

| Empty | Position | Use |
|---|---|---|
| `snap_end_a` | (0, 0, 0) | end_a mating-face centre; local +Y = wire direction. Put it on the PSU socket snap. |
| `snap_end_b` | (320.0, 0, 0) | end_b mating-face centre; local +Y = wire direction. Put it on the board/GPU snap. |
| `snap_wire_a` | (0, 12.0, 0) | Where the bundle leaves end_a (local +Z along the wire), for a spline. |
| `snap_wire_b` | (320.0, 12.0, 0) | Where the bundle leaves end_b. |

- **Tris:** 4,784 total.
  - end_a 564
  - end_b 564
  - wire 3656
- **Collision:** a `cable_24pin-col` box is kept in the `.blend` only.
- **Material:** one material (`cable_24pin`), PBR, opaque, single-sided.
- **References:** Molex Mini-Fit Jr 5557 data (4.2 mm pitch; RS 39-01-2240 24-way housing 51.6 x 15.1 mm), the ATX12V pinout, and photos of modular PSU cables (Corsair, Seasonic). Classroom rig: yellow/black PCIe wiring.
- **Credits:** all geometry and textures are original and procedural. No third-party assets or logos.
