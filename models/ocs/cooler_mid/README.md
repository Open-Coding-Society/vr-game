# cooler_mid: single-tower air CPU cooler, DeepCool AK400 class (Mid tier, AM5)

The look follows the AK400: four Ø6 mm nickel heat pipes rising from a direct-touch base through bare aluminium fins, under a black top cover, with a 120 mm fan clipped to one face. It is generic: no DeepCool logo or text.

- **Files:**
  - `cooler_mid.glb` (visual only)
  - `cooler_mid.blend` (source)
  - `cooler_mid_basecolor.png`, `cooler_mid_normal.png`, `cooler_mid_orm.png` (1024²)
  - previews
  - `src_scripts/`; shared helpers are `tools/cooler_helpers.py` and `tools/simple_mats.py`
- **Scale:** real world, 1 unit = 1 m. DeepCool spec:
  - Heatsink 120 × 45 × 152 mm; fan 120 × 120 × 25 mm.
  - About 154.5 mm tall to the pipe tips.
  - The fan sits on the −X face (glTF) and blows toward +X, the rear I/O side, as installed.
- **AM5 mounting:** two bars rest on top of the board's plastic AM5 retention brackets and are screwed at the 54 × 90 mm holes. The board pieces don't need to change in the game.
- **Origin / snap point:** the center of the contact face. glTF +Y is up.
  - **To install:** put the root at the board's `snap_cpu`, moved up by the CPU height along the snap's +Y: cpu_mid and cpu_high are 6.2 mm.
- **Nodes:** `cooler_mid` (root), with these pieces:
  - `_base` (contact plate, cap, crossbar, AM5 mount bars), `_heatpipes`, `_fins` (fin stack + top cover)
  - `_fan_frame`, `_fan_rotor`
  - `_fan_plug` (its own piece)
- **Snap empties** (glTF mm):

  | Empty | Position | Use |
  |---|---|---|
  | `snap_contact` | (0, 0, 0), local +Y down | Contact face on the CPU IHS. |
  | `snap_fan_lead` | (−44.5, 38.0, 56.0) | Fan wire exit at the bottom corner of the fan. |
  | `snap_fan_plug` | (0, 40.0, −90.0) | 4-pin plug mating face; it goes to the board's `snap_cpu_fan`. |

- **Test-fitted:**
  - On board_mid with cpu_mid and 4 × ram_mid, no intersections.
  - The fan clears the RAM heat spreaders.
- **Tris:** 5,020.
- **Collision:** a box `cooler_mid-col` is kept in the `.blend` only.
- **Material:** one material (`cooler_mid`), PBR, ORM packed, single-sided, opaque.
- **References:** DeepCool AK400 spec page and Newegg product photos (`refs/`; look only).
- **Credits:** all geometry and textures are original and procedural. No third-party assets, logos or trademarks.
