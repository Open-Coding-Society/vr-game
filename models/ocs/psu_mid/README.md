# psu_mid: 850 W 80 Plus Platinum ATX power supply, fully modular (Mid tier, the classroom rig's PSU)

The look follows the EVGA SuperNOVA 850 P2: sand-blasted gunmetal, grey crescents round the fan, and a black gloss side label. It is generic: no EVGA logo, "850 P2" or other text. The label is illegible print, and the efficiency badge is blank.

- **Files:**
  - `psu_mid.glb` (visual only)
  - `psu_mid.blend` (source)
  - `psu_mid_basecolor.png`, `psu_mid_normal.png`, `psu_mid_orm.png` (1024²)
  - previews, including `psu_mid_preview_cables.png` of the modular face
  - `src_scripts/`; the shared builders are `tools/build_psu.py` and `tools/build_psu_mats.py`
- **Scale:** real world, 1 unit = 1 m.
  - Body: 150 × 86 × 165 mm (GPU Monkey and BuildCores listings).
  - 140 mm fan under a stamped grille.
- **Origin / snap point:** the bottom center of the mounting (rear, AC) face.
  - glTF +Y is up, with the fan on top as in the classroom rig. The rear face is at z = 0 and faces +Z; the body runs along −Z.
- **Rear panel:** an upright C14 inlet with screw ears and an I / O rocker. The ECO switch is at the top of the modular face, as in the classroom photo.
- **Modular face:**
  - Top row: 24-pin, then 2 × CPU 8-pin.
  - Bottom row: 6 × VGA 8-pin and 4 × peripheral 6-pin.
  - The connectors use a 4.2 mm pitch. Each socket is a frame 1.8 mm deep, and its snap sits at the mouth.
- **Nodes:** `psu_mid` (root), with these pieces:
  - `_housing`, `_fan`, `_fan_grille`, `_rear_panel`
  - `_modular_panel` (sockets + ECO switch)
- **Snap empties** (glTF mm; local +Y points out of the socket, so the plug comes in along −Y local):

  | Empty | Position | Socket |
  |---|---|---|
  | `snap_ac` | (50.0, 40.0, 2.0) | AC inlet (cord along −Z) |
  | `snap_24pin` | (43.0, 66.0, −166.8) | ATX 24-pin |
  | `snap_cpu_1`, `_2` | (−5.0 / −18.0, 62.0, −166.8) | CPU / EPS 8-pin |
  | `snap_pcie_1` … `_6` | x 56.9 / 44.2 / 31.5 / 18.8 / 6.1 / −6.6, y 28.0, z −166.8 | VGA 8-pin (6+2 on the cable side) |
  | `snap_periph_1` … `_4` | x −19.3 / −32.0 / −44.7 / −57.4, y 30.0, z −166.8 | Peripheral 6-pin (SATA / Molex cables) |

- **Tris:** 7,704.
- **Collision:** a box `psu_mid-col` is kept in the `.blend` only.
- **Material:** one material (`psu_mid`), PBR, ORM packed, single-sided, opaque.
- **References:**
  - Tom's Hardware 850 P2 review photos (`refs/toms_1–2`).
  - Classroom photos of the real unit with its cables.
  - The EVGA G+ modular-panel photo, for the socket family layout.
- **Credits:** all geometry and textures are original and procedural. No third-party assets, logos or trademarks.
