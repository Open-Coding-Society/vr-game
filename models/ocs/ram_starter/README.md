# ram_starter: DDR4-2400 UDIMM, low-profile black heatspreader (Starter tier, 2×4 GB kit; one stick)

Modeled after the classroom's Corsair Vengeance LPX. It is generic: no logos or text, and the badge is a plain brushed-silver plate.

- **Files:**
  - `ram_starter.glb` (export for Godot, visual only)
  - `ram_starter.blend` (source)
  - `ram_starter_basecolor.png`, `ram_starter_normal.png`, `ram_starter_orm.png` (1024², PNG)
  - `src_scripts/` (procedural material and heatspreader build scripts; shared bake tools are in `tools/`)
- **Scale:** real world, 1 unit = 1 m.
  - PCB: 133.35 × 31.25 × 1.2 mm.
  - With heatspreader: 135 × 34.0 × 6.64 mm, matching Corsair's published LPX size.
- **Origin / snap point:** the bottom center of the edge connector. Installed pose: upright, length along X, +Y up in glTF.
- **DDR4 key notch:** 1.5 mm wide, 3.85 mm deep, centered 72.0 mm from the left edge as seen from the component side (-5.325 mm off center along X). This differs from DDR5 (ram_mid: -1.425 mm), so a DDR4 stick can't fit a DDR5 slot.
  - The edge connector is curved the DDR4 way: the ends rise 0.5 mm over the last 28.9 mm (left) and 22.95 mm (right).
- **Nodes:** `ram_starter` (root) → `ram_starter_pcb`, `ram_starter_chips`, `ram_starter_heatspreader_front`, `ram_starter_heatspreader_back`, each a separate piece for dissection.
- **Tris:** 4,416 visible (PCB 848, chips 396, each heatspreader 1,586).
- **Collision:** a box `ram_starter-col` is kept in the `.blend` only, not exported. Size 135 × 34.0 × 6.64 mm (X × Y × Z in Godot), spanning X -67.5 to +67.5 mm, Y 0 to 34.0 mm, Z -3.32 to +3.32 mm.
- **Material:** one material (`ram_starter`), PBR metallic-roughness, ORM packed (R = AO, G = roughness, B = metallic), single-sided, opaque.
  - Heatspreader: satin-black anodized aluminum (dielectric).
  - Badge: brushed metal.
  - Fingers: gold.
- **References:**
  - Kingston FURY Beast DDR4 datasheet drawing (KF432C16BB/8), used for the notch position and outline.
  - Corsair's DDR4 module dimension table, used for the LPX size.
  - Classroom photo of the Vengeance LPX, used for the heatspreader shape.
- **Credits:** all geometry and textures are original, made procedurally in Blender. No third-party assets, logos or trademarks.
