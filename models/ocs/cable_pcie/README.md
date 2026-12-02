# cable_pcie: PCIe 8-pin (6+2) GPU power cable (modular PSU to graphics card), the classroom rig's yellow/black wiring

A two-ended cable for Phase 2's `cable.gd`. Each end plug is its own piece, so the game can move each plug to its socket and redraw the wire between them. Generic and original: no brand marks.

- **Files:**
  - `cable_pcie.glb` (visual only)
  - `cable_pcie.blend` (source)
  - `cable_pcie_basecolor.png`, `cable_pcie_normal.png`, `cable_pcie_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. Shared helpers: `tools/build_cable.py` (geometry, ribbon UVs) and `tools/cable_mats.py` (materials).
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
- **Ends:**
  - `end_a` plugs into the PSU VGA socket (`snap_pcie_1`...).
  - `end_b` plugs into the GPU 8-pin socket (`snap_power` on the GPUs), 6+2 split plug.
- **Connectors:** Mini-Fit Jr 2 x 4; GPU end split 6+2, latch on the 6-pin part. Each plug's latch arm has a hook lip that clicks under the board / GPU latch ramp.
  - On the PSU end it rests on top of the ramp, because the PSU models' ramps sit flush on the PSU face.
- **Wires:** 8 x 18 AWG: pins 1-3 +12 V (yellow), 4-8 GND / sense (black).
  - They are modelled as a flat ribbon that fans out to the 4.2 mm pin pitch at each plug.
  - The texture shows each wire's colour and a groove between wires.
- **Default pose:**
  - Both plugs stand upright, mating face down, 300 mm apart along glTF +X.
  - The ribbon arches between them.
- **Origin:** `end_a`'s mating-face centre. Every end piece has its origin on its own mating face, with local +Y (glTF) pointing out of the socket along the wires.
- **Nodes:** `cable_pcie` (root), with these pieces:
  - `cable_pcie_end_a`
  - `cable_pcie_end_b`
  - `cable_pcie_wire` (the default routing; the game can replace or bend it between `snap_wire_a` and `snap_wire_b`)
- **Snap empties** (glTF mm, relative to the root):

| Empty | Position | Use |
|---|---|---|
| `snap_end_a` | (0, 0, 0) | end_a mating-face centre; local +Y = wire direction. Put it on the PSU socket snap. |
| `snap_end_b` | (300.0, 0, 0) | end_b mating-face centre; local +Y = wire direction. Put it on the board/GPU snap. |
| `snap_wire_a` | (0, 12.0, 0) | Where the bundle leaves end_a (local +Z along the wire), for a spline. |
| `snap_wire_b` | (300.0, 12.0, 0) | Where the bundle leaves end_b. |

- **Tris:** 2,564 total.
  - end_a 244
  - end_b 280
  - wire 2040
- **Collision:** a `cable_pcie-col` box is kept in the `.blend` only.
- **Material:** one material (`cable_pcie`), PBR, opaque, single-sided.
- **References:** Molex Mini-Fit Jr 5557 data (4.2 mm pitch; RS 39-01-2240 24-way housing 51.6 x 15.1 mm), the ATX12V pinout, and photos of modular PSU cables (Corsair, Seasonic). Classroom rig: yellow/black PCIe wiring.
- **Credits:** all geometry and textures are original and procedural. No third-party assets or logos.
