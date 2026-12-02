# ram_mid: DDR5-5600 UDIMM (Mid tier, 2×16 GB kit; one stick)

- **Files:**
  - `ram_mid.glb` (export for Godot)
  - `ram_mid.blend` (source)
  - `ram_mid_basecolor.png`, `ram_mid_normal.png`, `ram_mid_orm.png` (1024², PNG)
  - `src_scripts/` (procedural texture and bake scripts)
- **Scale:** real world, 1 unit = 1 m.
  - Board: 133.35 × 31.25 × 1.27 mm.
  - With heatspreader: 133.35 × 34.9 × 6.62 mm.
- **Origin / snap point:** the bottom center of the edge connector. Installed pose: upright, length along X, +Y up in glTF.
- **Key notch:** 1.50 mm wide, 3.85 mm deep, centered 68.10 mm from the left edge as seen from the component side (-1.425 mm off center). This is DDR5-specific; DDR4 differs.
- **Nodes:** `ram_mid` (root) → `ram_mid_pcb`, `ram_mid_chips`, `ram_mid_heatspreader_front`, `ram_mid_heatspreader_back` (separate pieces for dissection). The `.glb` is visual only.
- **Collision:** a box `ram_mid-col` is kept in the `.blend` only, not exported. Size 133.35 × 34.9 × 6.62 mm (X × Y × Z in Godot), spanning X -66.675 to +66.675 mm, Y 0 to 34.9 mm, Z -3.31 to +3.31 mm.
- **Tris:** 1,416 visible (PCB 560, chips 440, each heatspreader 208), plus 12 for collision.
- **Material:** one material (`ram_mid`), PBR metallic-roughness, ORM packed (R = AO, G = roughness, B = metallic), single-sided, opaque.
- **References:**
  - The Kingston FURY Beast DDR5 mechanical drawing (`refs/`), used for dimensions only.
  - Classroom photo of the Corsair Vengeance LPX, used for look.
- **Credits:** all geometry and textures are original, made procedurally in Blender. No third-party assets, logos or trademarks.
