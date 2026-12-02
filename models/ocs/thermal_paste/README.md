# thermal_paste: thermal paste on the CPU

- **Files:**
  - `thermal_paste.glb` (visual only)
  - `thermal_paste.blend` (source)
  - `thermal_paste_basecolor.png`, `thermal_paste_normal.png`, `thermal_paste_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`
- **Use:** parts list "Thermal paste". It is applied with `tool_paste_syringe` before the cooler goes on.
- **Pieces** (the game shows one at a time):
  - `thermal_paste_dot`: the pea-size dot as dispensed, 5.2 mm across and 2.25 mm high.
  - `thermal_paste_spread`: the thin layer left after the cooler is pressed down on an AM5 CPU (`cpu_mid`, `cpu_high`). It is about 30 x 30 mm and 0.15 mm thick, with an uneven edge, and stays inside the 31.8 mm heat-spreader top.
  - `thermal_paste_spread_small`: the same layer for `cpu_starter` (LGA1151), about 26 x 26 mm, inside its 29 mm heat-spreader top.
- **Material:** grey, non-metallic, slightly glossy.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
- **Origin:** the centre of the heat-spreader top.
- **Snap:** `snap_ihs` (origin).
- **Placement:** put the origin at the CPU's heat-spreader top centre. That is (0, 4.4, 0) mm on `cpu_starter` and (0, 6.2, 0) mm on `cpu_mid` / `cpu_high`, in the CPU's own frame. The cooler's cold plate overlaps the 0.15 mm layer, as it squeezes real paste.
- **Fit test (Dec 1):** each spread piece lies entirely on its CPU's flat heat-spreader top (0 edge points over the side).
- **Tris:** 782
