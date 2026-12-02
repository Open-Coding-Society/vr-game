# psu_starter: 500 W 80 Plus Bronze ATX power supply, non-modular (Starter tier)

The look follows the EVGA 500 BR class. It is generic: no EVGA logo or text, the side label is illegible print, and the efficiency badge is blank.

- **Files:**
  - `psu_starter.glb` (visual only)
  - `psu_starter.blend` (source)
  - `psu_starter_basecolor.png`, `psu_starter_normal.png`, `psu_starter_orm.png` (1024²)
  - previews
  - `src_scripts/` (config and materials); the shared builders are `tools/build_psu.py` and `tools/build_psu_mats.py`
- **Scale:** real world, 1 unit = 1 m.
  - Body: 150 × 86 × 140 mm (ATX PSU face 150 × 86).
  - 120 mm fan under a stamped grille.
  - Non-modular: the cables leave through a rubber grommet on the cable face.
- **Origin / snap point:** the bottom center of the mounting (rear, AC) face. That's where it seats in a case or frame PSU bay.
  - glTF +Y is up, with the fan on top as in the classroom frame rig. The rear face is at z = 0 and faces +Z; the body runs along −Z.
  - Rotate the root 180° about X for a fan-down case mount.
- **Rear panel:** an upright C14 AC inlet with screw ears, and a rocker switch printed I / O. The mounting holes follow the ATX pattern (measured from photos, ±2 mm; they are texture only).
- **Nodes:** `psu_starter` (root), with these pieces:
  - `_housing`, `_fan`, `_fan_grille`, `_rear_panel`
  - `_cable_grommet` (grommet + 22 mm sleeved bundle stub)
- **Snap empties** (glTF mm; local +Y is the direction the plug or cable comes in from):

  | Empty | Position | Use |
  |---|---|---|
  | `snap_ac` | (48.0, 40.0, 2.0) | AC inlet face; the power cord plugs in along −Z. |
  | `snap_cable_exit` | (40.0, 58.0, −165.0) | End of the fixed cable bundle stub. The 24-pin, EPS, PCIe and SATA cable models (`end_a`) attach here. |

- **Tris:** 4,960.
- **Collision:** a box `psu_starter-col` is kept in the `.blend` only. It covers the body plus the cable stub.
- **Material:** one material (`psu_starter`), PBR, ORM packed, single-sided, opaque.
- **References:**
  - EVGA product photos (Newegg listing images, in `refs/`; look only).
  - The ATX12V PSU design guide (150 × 86 face).
- **Credits:** all geometry and textures are original and procedural. No third-party assets, logos or trademarks.
