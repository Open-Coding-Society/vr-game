# cpu_starter: Intel Core i5-6500 style CPU (Skylake, LGA1151), Starter tier

This is generic: no Intel logo or text. The heatspreader markings are illegible blocks.

- **Files:**
  - `cpu_starter.glb` (visual only)
  - `cpu_starter.blend` (source)
  - `cpu_starter_basecolor.png`, `cpu_starter_normal.png`, `cpu_starter_orm.png` (1024²)
  - previews
  - `src_scripts/` (shared bake tools are in `tools/`)
- **Scale:** real world, 1 unit = 1 m.
  - Substrate: 37.5 × 37.5 × 0.8 mm.
  - Total height: 4.4 mm.
  - IHS: a 31.7 × 31.8 mm rim with ±X ears (34.0 mm across), and a 29.6 × 29.2 mm top plateau.
- **Origin / snap point:** the center of the bottom land (pad) face, which is the origin plane, so it lands flush in the socket. Lying flat, +Y up in glTF.
- **Socket keying:**
  - Two key notches on the ±X edges, centered 8 mm toward +Y (Blender +Y = glTF −Z).
  - Gold pin-1 triangle at the (−X, −Y) corner.
  - For the game: it only fits an LGA1151 socket, and only in the correct rotation.
- **Nodes:** `cpu_starter` (root) → `cpu_starter_substrate`, `cpu_starter_ihs`, `cpu_starter_die`. The IHS lifts off to show the die (dissectible).
- **Tris:** 468 (substrate 140, IHS 300, die 28).
- **Collision:** a box `cpu_starter-col` is kept in the `.blend` only. Size 37.5 × 4.4 × 37.5 mm (X × Y × Z in Godot), spanning Y 0 to 4.4 mm.
- **Material:** one material (`cpu_starter`), PBR, ORM packed, single-sided, opaque.
  - Green substrate with gold LGA lands (about 1,140, 0.9144 mm pitch, center capacitor field).
  - Satin nickel IHS.
- **References:**
  - Classroom photo of the ASRock H110 Pro BTC+ with the i5-6500 installed.
  - LGA115x IHS drawing.
  - AnandTech Skylake package analysis (0.8 mm substrate).
  - The total height is an estimate; Intel's drawing isn't public.
- **Credits:** all geometry and textures are original and procedural. No third-party assets, logos or trademarks.
