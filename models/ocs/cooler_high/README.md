# cooler_high: 360 mm AIO liquid CPU cooler, Arctic Liquid Freezer III 360 class (High-end tier, AM5)

A square pump block with a small VRM fan under a mesh top, two braided tubes, and a 398 mm radiator with three 120 mm fans. It is generic: no Arctic logo or text.

- **Files:**
  - `cooler_high.glb` (visual only)
  - `cooler_high.blend` (source)
  - `cooler_high_basecolor.png`, `cooler_high_normal.png`, `cooler_high_orm.png` (1024²)
  - previews
  - `src_scripts/`; shared helpers are `tools/cooler_helpers.py` and `tools/simple_mats.py`
- **Scale:** real world, 1 unit = 1 m. Arctic and review data:
  - Radiator 398 × 120 × 38 mm, plus 3 × 120 × 25 mm fans.
  - Pump block about 109 × 91 × 69 mm.
  - Tubes about 12 mm.
- **AM5 mounting:** bars rest on the board's plastic AM5 retention brackets (same as cooler_mid). The pump body clears the bracket clip lugs.
- **Origin / snap point:** the center of the pump's contact face. glTF +Y is up.
  - **To install:** put the root at the board's `snap_cpu`, moved up 6.2 mm (the CPU height) along the snap's +Y.
- **Default pose:** the radiator lies flat 211 mm above the contact face, as if top-mounted, with its fans underneath blowing up.
  - The radiator, fans, tubes and tube fittings are separate pieces, so the game can move the radiator to a case or frame mount (`snap_radiator_mount`).
  - The hoses can then be handled like the two-ended cables, using the four `snap_tube_*` ends.
- **Nodes:** `cooler_high` (root), with these pieces:
  - `_pump`, `_vrm_fan`
  - `_radiator`, `_fans`, `_fan_rotors`
  - `_tubes`, `_tube_fittings`
  - `_fan_plug` (its own piece)
- **Snap empties** (glTF mm):

  | Empty | Position | Use |
  |---|---|---|
  | `snap_contact` | (0, 0, 0), local +Y down | Contact face on the CPU IHS. |
  | `snap_radiator_mount` | (0, 249.0, 0) | Top face of the radiator, toward the case or frame. |
  | `snap_tube_pump_a` / `_b` | (∓12.0, 52.0, −61.5) | Hose ends at the pump fittings. |
  | `snap_tube_rad_a` / `_b` | (∓12.0, 188.0, −189.5) | Hose ends at the radiator fittings. |
  | `snap_fan_lead` | (−45.5, 20.0, 48.5) | Pump / fan PWM lead exit. |
  | `snap_fan_plug` | (0, 40.0, 90.0) | 4-pin plug mating face; it goes to the board's `snap_cpu_fan` (single daisy-chained lead, as on the real unit). |

- **Test-fitted:** on board_high with cpu_high and 4 × ram_high, no intersections.
- **Tris:** 9,272.
- **Collision:** a box `cooler_high-col` around the pump only is kept in the `.blend`.
- **Material:** one material (`cooler_high`), PBR, ORM packed, single-sided, opaque.
- **References:** Arctic data, Guru3D, Nikktech and OCinside reviews, and Newegg product photos (`refs/`; look only).
- **Credits:** all geometry and textures are original and procedural. No third-party assets, logos or trademarks.
