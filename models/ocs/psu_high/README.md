# psu_high: 1300 W 80 Plus Platinum ATX power supply, fully modular (High-end tier, also in the classroom rig)

The look follows the Antec HCP-1300 Platinum: matte black, a champagne-gold fan badge, and a black side panel. It is generic: no Antec logo, "1300 W" or other text. The label is illegible print, and the badge is a plain disc.

- **Files:**
  - `psu_high.glb` (visual only)
  - `psu_high.blend` (source)
  - `psu_high_basecolor.png`, `psu_high_normal.png`, `psu_high_orm.png` (1024²)
  - previews, including `psu_high_preview_cables.png`
  - `src_scripts/`; the shared builders are `tools/build_psu.py` and `tools/build_psu_mats.py`
- **Scale:** real world, 1 unit = 1 m.
  - Body: 150 × 86 × 190 mm (TechPowerUp and Nikktech).
  - 135 mm fan under a wire grille with a large center disc.
- **Origin / snap point:** the bottom center of the mounting (rear, AC) face.
  - glTF +Y is up, with the fan on top as in the classroom rig. The rear face is at z = 0 and faces +Z; the body runs along −Z.
- **Rear panel:** an upright C14 inlet with screws above and below, and an I / O rocker. Positions were measured from TechPowerUp's rear photo.
- **Modular face:** measured from TechPowerUp's panel photo (`refs/psu_modular.jpg`).
  - Top left: 24-pin and the 2-pin OC-Link.
  - Top right: 6 vertical 8-pin sockets (12V1).
  - Below: two rows of three 2 × 8 dual sockets.
  - The 24-pin is kept as 2 × 12 so it matches the cable models.
  - Bottom right: one **12V-2x6 (16-pin)** header (added Dec 2). The real HCP-1300 has none; the game treats the high tier as an ATX 3.1 unit, as the parts list describes it. It uses the same geometry as `gpu_high`'s header (2 × 6 power cavities at 3.0 mm pitch, 4-pin sense block, latch catch on top) and stands 12 mm out of the cable face.
- **Nodes:** `psu_high` (root), with these pieces:
  - `_housing`, `_fan`, `_fan_grille`, `_rear_panel`, `_modular_panel`
- **Snap empties** (glTF mm; local +Y points out of the socket):

  | Empty | Position | Socket |
  |---|---|---|
  | `snap_ac` | (49.5, 43.0, 2.0) | AC inlet (cord along −Z) |
  | `snap_24pin` | (35.8, 55.7, −191.8) | ATX 24-pin |
  | `snap_cpu_1`, `_2` | (2.3 / −9.3, 60.6, −191.8) | 8-pin (CPU / EPS) |
  | `snap_pcie_1` … `_4` | x −20.8 / −32.3 / −43.9 / −55.5, y 60.6, z −191.8 | 8-pin (PCIe) |
  | `snap_pcie_5` … `_7` | x 27.7 / −8.1 / −43.9, y 37.1, z −191.8 | 2 × 8 dual PCIe |
  | `snap_periph_1` … `_3` | x 27.7 / −8.1 / −43.9, y 11.7, z −191.8 | 2 × 8 peripheral (SATA / Molex cables) |
  | `snap_12v2x6` | (60.0, 20.0, −202.0) | 12V-2x6 header mating face. Put `cable_12v2x6`'s `snap_end_a` (or `_b`) here; local +Z points out of the header, with the latch side up. Fit-tested Dec 2: no overlap. |

- **Tris:** 8,456.
- **Collision:** a box `psu_high-col` is kept in the `.blend` only.
- **Material:** one material (`psu_high`), PBR, ORM packed, single-sided, opaque.
- **References:**
  - TechPowerUp HCP-1300 review photos (`refs/psu_*.jpg`; look and measurements only).
  - A classroom photo of the real unit.
- **Credits:** all geometry and textures are original and procedural. No third-party assets, logos or trademarks.
