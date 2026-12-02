# ram_high: DDR5-6400 UDIMM, dual-rank, tall heatspreader with light bar (High-end tier, 2×32 GB kit; one stick)

This is a generic design, with no logos or text. Proportions follow the Kingston FURY Renegade DDR5-6400 datasheet (133.35 × 44 × 8.6 mm), but the styling is original.

- **Files:**
  - `ram_high.glb` (visual only)
  - `ram_high.blend` (source)
  - `ram_high_basecolor.png`, `ram_high_normal.png`, `ram_high_orm.png` (1024², PNG)
  - previews
  - `src_scripts/` (procedural materials; shared bake tools are in `tools/`)
- **Scale:** real world, 1 unit = 1 m.
  - PCB: 133.35 × 31.25 × 1.27 mm.
  - Assembled: 133.35 × 44.0 × 8.6 mm.
- **Origin / snap point:** the bottom center of the edge connector. Installed pose: upright, length along X, +Y up in glTF.
- **DDR5 key notch:** 1.5 mm wide, 3.85 mm deep, at x = -1.425 mm, the same as ram_mid. That puts it 68.10 mm from the left as seen from the component side.
- **Nodes:** `ram_high` (root) → `ram_high_pcb`, `ram_high_chips` (8 DRAM per side, PMIC, SPD), `ram_high_heatspreader_front`, `ram_high_heatspreader_back`, `ram_high_lightbar`. Each is a separate piece for dissection.
- **Tris:** 3,036 visible (PCB 560, chips 792, each heatspreader 760, light bar 164).
- **Collision:** a box `ram_high-col` is kept in the `.blend` only, not exported. Size 133.35 × 44.0 × 8.6 mm (X × Y × Z in Godot), spanning X ±66.675 mm, Y 0 to 44.0 mm, Z ±4.3 mm.
- **Material:** one material (`ram_high`), PBR metallic-roughness, ORM packed (R = AO, G = roughness, B = metallic), single-sided, opaque.
  - Brushed silver aluminum with gunmetal accents.
  - Frosted light bar: opaque, not emissive. Emission can be added in Godot for RGB.
- **References:** the Kingston FURY Renegade DDR5-6400 datasheet (KF564C32RSA-32), for the overall size; the Kingston FURY Beast DDR5 drawing, for the PCB and notch.
- **Credits:** all geometry and textures are original, made procedurally in Blender. No third-party assets, logos or trademarks.
