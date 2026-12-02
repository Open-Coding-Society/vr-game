# case: ATX mid-tower PC case (Act 3 starts here)

- **Files:**
  - `case.glb` (visual only)
  - `case.blend` (source)
  - `case_basecolor.png`, `case_normal.png`, `case_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. Shared: `tools/geo_helpers.py`, `tools/simple_mats.py`.
- **What it is:** a generic mid-tower (Corsair 4000D / Fractal Pop class), 230 W x 463 D x 478 H mm including the feet and the mesh front. Black steel. No logos.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
- **Origin:** the floor, at the centre of the footprint.
- **Facing:** the front faces glTF +Z. The glass side is on −X; the board tray is on +X.
- **Built around this project's parts** (fit-tested Dec 1 with board_high, board_mid, board_starter, psu_high and gpu_high; no clashes):
  - **Boards** mount upright: rear I/O to the back, CPU up.
    - The standoffs are the union of the holes measured on `board_starter` (208 mm) and on `board_mid` / `board_high` (ATX 244 mm). Their tops sit 0.2 mm under the PCB.
    - Use `snap_board_atx` for the mid and high boards and `snap_board_starter` for the starter board. Put the board root on the snap with no offset.
  - **Expansion slots:** 7 on the boards' PCIe grid (20.32 mm pitch).
    - Each removable `case_slot_cover_N` has the same shape as a card bracket. Its screw tab reaches through to the external `case_slot_rail`.
    - Remove covers 2 and 3 for the 2-slot `gpu_high`, which sits in the board's `snap_pcie_x16_1`.
  - **PSU:** fan-down in the bottom rear under the shroud. Put the PSU root on `snap_psu`; it is rotated for fan-down.
  - **Fans:** 3 x 120 mm front (a 360 radiator fits at `snap_rad_front`) and 1 x 120 mm rear. There are 2 x 140 mm top mounts.
  - **Drives:** a 2-sled cage under the shroud front. Its +X wall is an open frame (Dec 2), so an `hdd` with `cable_sata_data` and `cable_sata_power` plugged in fits in either bay; fit-tested with no overlap.
  - **Front I/O:** on the top front. Power button, 2 x USB-A, USB-C and audio. The USB ports are decoration only (no cavity); nothing plugs into them in the game.
- **Pieces:**
  - `case_chassis`
  - `case_front`: mesh front panel. The holes are left to texture or Godot.
  - `case_front_io`, `case_fans`, `case_feet`
  - `case_slot_cover_1` … `_7`, `case_slot_rail`
  - `case_panel_left`: glass only. Give it a transparent material override in Godot, for example alpha 0.35, because the atlas is opaque.
  - `case_panel_left_frame`: the steel rear strip and lip of the left panel. Move it together with `case_panel_left`.
  - `case_panel_right`: steel.
  - `case_panel_screws`
- **Removing the side panels (screwdriver):** 2 rear screws per panel, at `snap_screw_l1/l2` and `snap_screw_r1/r2`. Unscrew them along local −Y (glTF), then slide the panel off.
- **Snap empties** (glTF mm, relative to the root):

| Empty | Position | Use |
|---|---|---|
| `snap_board_atx` / `snap_board_starter` | (83.7, 264, −99.5) / (83.7, 264, −117.5) | Board root (rotated; the boards' rear edges align at the I/O opening) |
| `snap_psu` | (0, 103.5, −223.5) | PSU root, fan-down |
| `snap_slot_1` … `_7` | x −35, y 247.5 … 125.6, z −230 | Slot screws (through the tab into the rail) |
| `snap_io_shield` | (60.2, 336.1, −223.5) | Rear I/O opening centre |
| `snap_fan_front_1..3`, `snap_fan_rear`, `snap_rad_front` | see the glb | Fan / radiator mounts; local +Y (glTF) is the airflow |
| `snap_fan_top_1/2` | (0, 476.5, 95 / −45) | 140 mm top mounts (empty) |
| `snap_drive_1/2` | (−19, 21.5 / 61.5, 95) | Drive sleds in the cage; slide out along +X |
| `snap_power_button`, `snap_front_usb_1/2` | top front | Front I/O |
| `snap_fp_header` | (88, 458, 173) | Front-panel cable exit, toward the board's header |
| `snap_cable_1` | (90, 275, 38.5) | Tray cable grommet, in front of the board |
| `snap_panel_left` / `_right` | (∓115, 245, 0) | Side panel attach frames |
| `snap_screw_l1/l2/r1/r2` | rear, z −230 | Panel screws (screwdriver) |

- **Tris:** 3,072
