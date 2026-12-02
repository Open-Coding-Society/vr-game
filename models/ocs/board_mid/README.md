# board_mid: B650 ATX motherboard, AM5 (Mid tier)

The proportions and layout follow the MSI MAG B650 TOMAHAWK WIFI. It is generic: no MSI or AMD logos, and no TOMAHAWK or MAG artwork or text.

- **Files:**
  - `board_mid.glb` (visual only)
  - `board_mid.blend` (source)
  - `board_mid_basecolor.png`, `board_mid_normal.png`, `board_mid_orm.png` (2048²)
  - previews, plus `board_mid_fit_test.png` (cpu_mid, 4 × ram_mid, gpu_mid and storage_mid seated)
  - `src_scripts/`: `build_geo.py`, `build_mats.py`, `finalize.py`, `fit_test.py`. The headless runner is `tools/run_board_pipeline.py`.
- **Scale:** real world, 1 unit = 1 m.
  - Board: 305 × 244 mm (ATX), 1.6 mm PCB.
  - Positions were measured off MSI's top-down photo at 2.32 px/mm. The AM5 cooler holes measure 54 × 91.6 mm in it, against the real 54 × 90, so it's within about 2%.
- **Orientation:** board flat, +Y up (glTF), origin at the board center on the PCB bottom face.
  - Rear I/O edge at glTF +X (+122 mm).
  - The top edge (8-pin EPS / VRM) is at glTF +Z (+152.5).
  - Seen from above with the top edge away from you, the I/O is on the left, like the real board.
- **Contents:**
  - AM5 socket with ILM, lever and the two plastic cooler retention brackets (54 × 90 mm holes).
  - 4 × DDR5 DIMM slots.
  - PCIe: x16 with steel armour (CPU lanes); x16 mechanical, x4 electrical (chipset), 3 slots lower; x1.
  - 2 × M.2 (M-key NVMe), each under a lift-off heatsink.
  - 6 × SATA: 4 right-angle on the front edge, 2 on the bottom edge.
  - 24-pin, 2 × 8-pin EPS, CPU_FAN and PUMP_FAN headers.
  - Rear I/O after the real panel: BIOS-flash button, DP + HDMI, 2.5G LAN, 10 USB-A + USB-C, WiFi SMA, 5 audio jacks + optical.
  - VRM caps, CMOS cell, audio caps with the gold isolation trace, edge headers and the 9 ATX holes.
- **Nodes:** `board_mid` (root), with each child a separate dissectible piece:
  - `_pcb`, `_socket`, `_dimm_slots`, `_pcie_x16`, `_pcie_x1`
  - `_m2_sockets`, `_m2_heatsink_1`, `_m2_heatsink_2`
  - `_chipset_heatsink`, `_vrm_heatsink_top`, `_vrm_heatsink_left`, `_io_shroud`
  - `_io_ports`, `_sata_ports`, `_power_connectors`, `_components`
- **Snap empties:** positions in glTF mm. Local +Y is the direction the part or cable comes in from.

  | Empty | Position (mm) | Seats |
  |---|---|---|
  | `snap_cpu` | (−4.1, 3.38, 61.6) | AM5 seating plane, the CPU land face. Rotated 180° about Y, so the notches of `cpu_mid` / `cpu_high` meet the socket keys. |
  | `snap_f_panel` | (−110.0, 10.3, −147.0) | F_PANEL front-panel header (2 × 5, 2.54 mm, pin 10 missing as the key), the plug seat on the pin tips. Put `cable_front_panel`'s `snap_end_b` here with no rotation; its blocked cavity lines up with the missing pin. Fit-tested Dec 2: no overlap. |
  | `snap_ram_1` … `_4` | (−62.3 / −71.8 / −81.3 / −90.8, 3.6, 60.4) | DIMM floor, stick along glTF Z. DDR5 key at the `ram_mid` / `ram_high` notch. |
  | `snap_pcie_x16_1` | (34.0, 4.6, −32.0) | Finger-span center at the slot floor; bracket toward +X. Same convention as `board_starter` (PCIe CEM Fig. 63). |
  | `snap_pcie_x16_2` | (34.0, 4.6, −92.96) | The x4 slot, 3 slots below. |
  | `snap_m2_1` / `snap_m2_1_screw` | (77.0, 3.1, −10.9) / (−3.0, 3.1, −10.9) | Card bottom at the socket; the card runs toward −X (rotated 180° about Y). The screw snap is the 2280 standoff top; the drive's own `snap_m2_screw` sits 0.8 mm higher. |
  | `snap_m2_2` / `snap_m2_2_screw` | (6.0, 3.1, −116.3) / (−74.0, 3.1, −116.3) | Same. |
  | `snap_sata_1` … `_4` | (−122.6, 4.6 / 10.4, −59.8 / −77.5) | Right-angle port mouths on the front edge; the cable comes in along +X (local +Y points to −X). |
  | `snap_sata_5`, `_6` | (−68.0 / −86.0, 5.1, −153.1) | Ports on the bottom edge; the cable comes in from −Z. |
  | `snap_24pin` | (−115.1, 11.1, 51.7) | Connector top; plug from +Y. |
  | `snap_cpu_8pin`, `snap_cpu_8pin_2` | (55.8 / 74.8, 11.1, 146.7) | EPS connector tops. |
  | `snap_cpu_fan` | (−55.0, 8.1, 147.5) | CPU_FAN header. |

- **Game notes:**
  - To install an M.2 drive, the player lifts `_m2_heatsink_1` / `_2` off. A drive with its own heatsink (`storage_high`) only fits with the board heatsink removed, as in real life.
  - A long GPU in slot 1 overhangs the front edge and covers the chipset heatsink, the SATA stack and the lower slots, like a real 3-slot card.
- **Test-fitted (no intersections):**
  - `cpu_mid` and `cpu_high`, plus `ram_mid` × 4.
  - `gpu_starter`, `gpu_mid` and `gpu_high` in x16_1; `gpu_mid` and `gpu_high` in x16_2.
  - `storage_mid` in both M.2 slots, with the board heatsinks on.
  - The only contact is the CPU IHS touching the ILM load plate, which is intended.
- **F_PANEL (Dec 2):** the front-panel header is now a real 2 × 5 pin header (black 2.5 mm base, 9 gold 0.64 mm pins up to 8.5 mm; pin 10 is the key) instead of a solid block, with `snap_f_panel` on it.
- **Tris:** 12,376.
- **Collision:** a box `board_mid-col` is kept in the `.blend` only. It spans X −122.6 to +124.5 mm, Y 0 to 42 mm, Z −153.1 to +152.5 mm (glTF).
- **Material:** one material (`board_mid`), PBR, ORM packed, single-sided, opaque.
- **Downsizing:** textures are 2048², which only the boards are allowed. If the Quest frame rate needs it, make a 1024² version by downscaling the three PNGs (e.g. Godot import "Size Limit" 1024); the UVs need no change.
- **Build order:** `build_geo.py` (pre-mirror) → `build_mats.py` → atlas → bakes → `finalize.py` (handedness mirror) → export.
  - Headless: `blender -b models/board_mid/board_mid.blend --python tools/run_board_pipeline.py -- board_mid tex`, then the same command with `fin` instead of `tex`.
- **References:** MSI MAG B650 TOMAHAWK WIFI product gallery (`refs/msi_1–5`, used for layout and look only), PCIe CEM R4.0, and the WikiChip AM5 package height.
- **Credits:** all geometry and textures are original and procedural. No third-party assets, logos or trademarks.
