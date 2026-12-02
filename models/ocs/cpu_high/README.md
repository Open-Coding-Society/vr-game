# cpu_high: AMD Ryzen 9 9950X style CPU (AM5 / LGA1718), High-end tier

This is generic: no AMD logo or text. The IHS etch is illegible blocks.

- **Files:**
  - `cpu_high.glb` (visual only)
  - `cpu_high.blend` (source)
  - `cpu_high_basecolor.png`, `cpu_high_normal.png`, `cpu_high_orm.png` (1024Â²)
  - previews
  - built by the shared scripts `tools/build_am5_cpu.py` (NAME, NCCD=2) and `tools/build_am5_mats.py`
- **Scale:** real world, 1 unit = 1 m.
  - Substrate: 40 Ã— 40 Ã— 1.2 mm.
  - Total height: 6.2 mm. This is estimated from WikiChip's 7.98 mm PCB-to-lid height in the socket.
  - IHS: AM5 "octopus" type, a 32 Ã— 32 mm top with 8 feet reaching 38.6 mm. 48 Ã— 0402 capacitors sit in the gaps between the feet.
- **Origin / snap point:** the center of the bottom land face, which is the origin plane, so it lands flush in the socket. Lying flat, +Y up in glTF.
- **Socket keying:**
  - Notches on the Â±Y edges at x = âˆ’12.5 mm (Blender coordinates; Â±Z edges in glTF).
  - Gold triangle at the (âˆ’X, âˆ’Y) corner.
  - For the game: AM5 socket only, one rotation.
- **Nodes:** `cpu_high` (root) â†’ `cpu_high_substrate` (with caps), `cpu_high_ihs`, `cpu_high_dies` (2 CCDs + IOD, gold-plated). The IHS lifts off (dissectible).
- **Tris:** 1,444 (substrate 620, IHS 788, dies 36).
- **Collision:** a box `cpu_high-col` is kept in the `.blend` only. Size 40 Ã— 6.2 Ã— 40 mm (X Ã— Y Ã— Z in Godot), spanning Y 0 to 6.2 mm.
- **Material:** one material (`cpu_high`), PBR, ORM packed, single-sided, opaque. Dark green substrate with about 1,710 gold lands (0.81 Ã— 0.94 mm staggered grid).
- **References:**
  - TechPowerUp render of the AM5 IHS.
  - WikiChip and Wikipedia Socket AM5 pages.
  - Club386, Wccftech, TweakTown and HotHardware delid photos, for the CCD/IOD layout.
- **Credits:** all geometry and textures are original and procedural. No third-party assets, logos or trademarks.
