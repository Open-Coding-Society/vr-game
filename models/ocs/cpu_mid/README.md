# cpu_mid: AMD Ryzen 5 7600 style CPU (AM5 / LGA1718), Mid tier

This is generic: no AMD logo or text. The IHS etch is illegible blocks.

- **Files:**
  - `cpu_mid.glb` (visual only)
  - `cpu_mid.blend` (source)
  - `cpu_mid_basecolor.png`, `cpu_mid_normal.png`, `cpu_mid_orm.png` (1024²)
  - previews
  - built by the shared scripts `tools/build_am5_cpu.py` (NAME, NCCD=1) and `tools/build_am5_mats.py`
- **Scale:** real world, 1 unit = 1 m.
  - Substrate: 40 × 40 × 1.2 mm.
  - Total height: 6.2 mm. This is estimated from WikiChip's 7.98 mm PCB-to-lid height in the socket.
  - IHS: AM5 "octopus" type, a 32 × 32 mm top with 8 feet reaching 38.6 mm. 48 × 0402 capacitors sit in the gaps between the feet.
- **Origin / snap point:** the center of the bottom land face, which is the origin plane, so it lands flush in the socket. Lying flat, +Y up in glTF.
- **Socket keying:**
  - Notches on the ±Y edges at x = −12.5 mm (Blender coordinates; ±Z edges in glTF).
  - Gold triangle at the (−X, −Y) corner.
  - For the game: AM5 socket only, one rotation.
- **Nodes:** `cpu_mid` (root) → `cpu_mid_substrate` (with caps), `cpu_mid_ihs`, `cpu_mid_dies` (1 CCD + IOD, gold-plated). The IHS lifts off (dissectible).
- **Tris:** 1,432 (substrate 620, IHS 788, dies 24).
- **Collision:** a box `cpu_mid-col` is kept in the `.blend` only. Size 40 × 6.2 × 40 mm (X × Y × Z in Godot), spanning Y 0 to 6.2 mm.
- **Material:** one material (`cpu_mid`), PBR, ORM packed, single-sided, opaque. Dark green substrate with about 1,710 gold lands (0.81 × 0.94 mm staggered grid).
- **References:**
  - TechPowerUp render of the AM5 IHS.
  - WikiChip and Wikipedia Socket AM5 pages.
  - Club386, Wccftech, TweakTown and HotHardware delid photos, for the CCD/IOD layout.
- **Credits:** all geometry and textures are original and procedural. No third-party assets, logos or trademarks.
