# board_high: X870E ATX motherboard, AM5 (High-end tier)

The proportions and layout follow the MSI MPG X870E CARBON WIFI. It is generic: no MSI or AMD logos, and none of the dragon, CARBON or MPG artwork or text. The line art on the covers is original.

- **Files:**
  - `board_high.glb` (visual only)
  - `board_high.blend` (source)
  - `board_high_basecolor.png`, `board_high_normal.png`, `board_high_orm.png` (2048²)
  - previews, plus `board_high_fit_test.png` (cpu_high, 4 × ram_high, gpu_high and storage_mid seated)
  - `src_scripts/`: `build_geo.py`, `build_mats.py`, `finalize.py`. The fit test and headless runner are shared with `board_mid` (`tools/run_board_pipeline.py`).
- **Scale:** real world, 1 unit = 1 m.
  - Board: 305 × 244 mm (ATX), 1.6 mm PCB.
  - Positions were measured off MSI's top-down photo at 3.71 px/mm. The AM5 cooler holes measure 54 × 90.5 mm in it, against the real 54 × 90.
- **Orientation:** board flat, +Y up (glTF), origin at the board center on the PCB bottom face.
  - Rear I/O edge at glTF +X (+122 mm).
  - The top edge (8-pin EPS / VRM) is at glTF +Z.
  - Seen from above with the top edge away from you, the I/O is on the left, like the real board.
- **Contents:**
  - AM5 socket with ILM, lever and cooler retention brackets.
  - 4 × DDR5 DIMM slots.
  - 3 × PCIe x16 housings: slots 1 and 2 have steel armour; slot 3 is x4 electrical.
  - 4 × M.2 (M-key NVMe):
    - M2_1 (Gen5, CPU) sits under the finned bar above slot 1.
    - M2_2 to M2_4 sit under the big lower cover.
  - 4 × right-angle SATA on the front edge.
  - 24-pin, 2 × 8-pin EPS, and the 6-pin PCIE_PWR1 auxiliary on the bottom edge.
  - Fan headers, EZ debug LED, and onboard power/reset buttons.
  - Rear I/O after the real panel:
    - 8 × USB-A 10G, HDMI and 4 × USB-C
    - Flash-BIOS / Clear-CMOS / Smart buttons
    - 2.5G and 5G LAN
    - WiFi SMA
    - audio + optical
- **Nodes:** `board_high` (root), with each child a separate dissectible piece:
  - `_pcb`, `_socket`, `_dimm_slots`, `_pcie_x16`
  - `_m2_sockets`, `_m2_heatsink_1`, `_m2_heatsink_2`
  - `_chipset_heatsink`, `_vrm_heatsink_top`, `_vrm_heatsink_left`, `_io_shroud`
  - `_io_ports`, `_sata_ports`, `_power_connectors`, `_components`
- **Snap empties:** positions in glTF mm. Local +Y is the direction the part or cable comes in from.

  | Empty | Position (mm) | Seats |
  |---|---|---|
  | `snap_cpu` | (−11.5, 3.38, 63.8) | AM5 seating plane. Rotated 180° about Y, so the notches of `cpu_mid` / `cpu_high` meet the socket keys. |
  | `snap_f_panel` | (−109.25, 10.3, −147.0) | F_PANEL front-panel header (2 × 5, 2.54 mm, pin 10 missing as the key), the plug seat on the pin tips. Put `cable_front_panel`'s `snap_end_b` here with no rotation; its blocked cavity lines up with the missing pin. Fit-tested Dec 2: no overlap. |
  | `snap_ram_1` … `_4` | (−68.0 / −76.7 / −85.4 / −94.1, 3.6, 62.0) | DIMM floor, stick along glTF Z. DDR5 key at the `ram_mid` / `ram_high` notch. |
  | `snap_pcie_x16_1` / `_2` / `_3` | (34.0, 4.6, −30.2 / −111.48 / −131.8) | Finger-span center at the slot floor; bracket toward +X (PCIe CEM Fig. 63). |
  | `snap_m2_1` / `snap_m2_1_screw` | (−46.0, 3.1, −4.8) / (34.0, 3.1, −4.8) | Card bottom at the socket; the card runs toward +X (no rotation). The screw snap is the 2280 standoff top. |
  | `snap_m2_2` … `_4` (+ `_screw`) | (−6.0, 3.1, −46.0 / −70.0 / −94.0); screws at x 74.0 | Same, under the lower cover. |
  | `snap_sata_1` … `_4` | (−122.6, 4.6 / 10.4, −58.5 / −80.5) | Right-angle port mouths on the front edge; the cable comes in along +X. |
  | `snap_24pin` | (−116.0, 11.1, 55.8) | Connector top; plug from +Y. |
  | `snap_cpu_8pin`, `snap_cpu_8pin_2` | (51.1 / 70.0, 11.1, 147.4) | EPS connector tops. |
  | `snap_pcie_aux` | (14.0, 11.1, −146.4) | 6-pin PCIE_PWR1 (extra slot power), plug from +Y. |
  | `snap_cpu_fan` | (−72.0, 8.1, 145.5) | CPU_FAN header. |

- **Game notes:**
  - To install a drive, lift `_m2_heatsink_1` (M2_1) or `_m2_heatsink_2` (M2_2–4) off.
  - A drive with its own heatsink (`storage_high`) only fits with the board heatsink removed.
  - Everything under the GPU areas is kept below 13.6 mm, so every GPU seats in any x16 slot.
- **Test-fitted (no intersections):**
  - `cpu_high` and `cpu_mid`, plus RAM × 4.
  - `gpu_high` in x16_1, `gpu_mid` in x16_2, `gpu_starter` in x16_3.
  - `storage_mid` in all four M.2 slots, with the covers on.
  - The only contact is the CPU IHS touching the ILM load plate, which is intended.
- **F_PANEL (Dec 2):** the front-panel header is now a real 2 × 5 pin header (black 2.5 mm base, 9 gold 0.64 mm pins up to 8.5 mm; pin 10 is the key) instead of a solid block, with `snap_f_panel` on it.
- **Tris:** 14,240.
- **Collision:** a box `board_high-col` is kept in the `.blend` only. It spans X −122.6 to +124.5 mm, Y 0 to 44 mm, Z ±152.5 mm (glTF).
- **Material:** one material (`board_high`), PBR, ORM packed, single-sided, opaque.
- **Downsizing:** textures are 2048², which only the boards are allowed. For a Quest frame-rate fallback, downscale the three PNGs to 1024² (e.g. Godot import "Size Limit" 1024); the UVs need no change.
- **Build order:** `build_geo.py` (pre-mirror) → `build_mats.py` → atlas → bakes → `finalize.py` (handedness mirror) → export.
  - Headless: `blender -b models/board_high/board_high.blend --python tools/run_board_pipeline.py -- board_high tex`, then the same command with `fin` instead of `tex`.
- **References:** MSI MPG X870E CARBON WIFI product gallery (`refs/msi_1–5`, used for layout and look only), PCIe CEM R4.0, and the WikiChip AM5 package height.
- **Credits:** all geometry and textures are original and procedural. No third-party assets, logos or trademarks.
