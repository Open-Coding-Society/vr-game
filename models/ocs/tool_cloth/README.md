# tool_cloth: microfibre cleaning cloth (folded)

- **Files:**
  - `tool_cloth.glb` (visual only)
  - `tool_cloth.blend` (source)
  - `tool_cloth_basecolor.png`, `tool_cloth_normal.png`, `tool_cloth_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. Shared: `tools/geo_helpers.py`, `tools/simple_mats.py`.
- **Use:** parts list section 7, "Cleaning cloth". Act 2 "Reseat the cooler" (`scenes/tools/cloth.tscn`), for wiping the old thermal paste off.
- **Build:** a blue microfibre cloth, 300 mm square, folded in quarters.
  - 150 x 150 mm, up to about 6 mm thick, gently rumpled, with a slightly wavy outline.
  - The two fold edges (−X, −Y) are thick and rounded. The open hemmed edges (+X, +Y) thin out and have a darker hem.
  - It's one smooth-shaded piece (`tool_cloth_cloth`). No logos.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
- **Origin:** the centre of the bottom. It lies on the mat.
- **Snap empties:**
  - `snap_grip` (0, 5, 0): top centre, the hand grab point.
  - `snap_wipe` (0, 0, 0), flipped: the bottom face that touches the cooler or CPU. Its local +Y (glTF) points out of the wiping face.
- **Tris:** 896
