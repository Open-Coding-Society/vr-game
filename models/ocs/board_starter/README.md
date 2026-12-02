# board_starter: ASRock H110 Pro BTC+ style mining motherboard (Starter tier, the classroom rig's board)

This is generic: no ASRock or Intel logos or text. The silkscreen is outlines plus illegible marks.

- **Files:**
  - `board_starter.glb` (visual only)
  - `board_starter.blend` (source)
  - `board_starter_basecolor.png`, `board_starter_normal.png`, `board_starter_orm.png` (2048²)
  - previews, plus `board_starter_fit_test.png` (RAM, CPU, GPU and M.2 seated on the snaps)
  - `src_scripts/build_geo.py` and `src_scripts/build_mats.py`
- **Scale:** real world, 1 unit = 1 m.
  - Board: 305 × 208 mm (ASRock spec, "ATX 12.0 × 8.2 in"), 1.6 mm PCB.
  - Layout from the ASRock manual (1.3 Motherboard Layout) and the classroom photo.
- **Origin:** the board center, on the bottom face of the PCB. The board lies flat, +Y up in glTF.
  - Rear I/O edge at glTF +X (+104 mm).
  - The 305 mm rear edge runs along glTF Z. The CPU/8-pin end is at glTF +Z (+152.5). Seen from above (+Y) with that end away from you, the I/O is on the left, like the real board.
- **Contents:**
  - LGA1151 socket with a load plate and lever.
  - 2 × DDR4 DIMM.
  - 1 × PCIe x16 (PCIE2) and 12 × PCIe x1. Mining layout; white and black slots alternate, as on the real board.
  - 1 × M.2 2280. SATA-only on this board, so the game rule must reject NVMe; the mesh is the same either way.
  - 4 × vertical SATA ports.
  - 24-pin, 8-pin CPU (EPS) and CPU_FAN connectors, plus 2 × Molex (PCIE_PWR) and a SATA power header.
  - Rear I/O: PS/2 × 2, DVI-D, USB, RJ45 and audio.
  - VRM chokes and caps, a CMOS cell, headers, and real mounting holes.
- **Nodes:** `board_starter` (root), with dissectible pieces:
  - `_pcb`, `_socket`, `_dimm_slots`
  - `_pcie_x16`, `_pcie_x1`, `_m2_socket`, `_sata_ports`
  - `_power_connectors`, `_io_ports`, `_components`
  - `_chipset_heatsink` (separate; this board has no VRM heatsink)
- **Snap empties:** positions are in glTF meters × 1000. Local +Y is the direction the part or cable comes in from (glTF).

  | Empty | Position (mm) | Seats |
  |---|---|---|
  | `snap_cpu` | (−1.6, 4.2, 84.9) | Socket seating plane. Rotated 180° about Y (glTF), so `cpu_starter`'s notches meet the socket keys. |
  | `snap_f_panel` | (88.0, 10.3, −147.0) | F_PANEL front-panel header (2 × 5, 2.54 mm, pin 10 missing as the key), the plug seat on the pin tips. Put `cable_front_panel`'s `snap_end_b` here with no rotation; its blocked cavity lines up with the missing pin. Fit-tested Dec 2: no overlap. |
  | `snap_ram_1` | (−61.0, 3.6, 75.7) | DIMM floor for the RAM origin. Rotated about Y (glTF) so the stick length runs along the slot (glTF Z). DDR4 key at the `ram_starter` notch. |
  | `snap_ram_2` | (−72.8, 3.6, 75.7) | Same as `snap_ram_1`. |
  | `snap_pcie_x16_1` | (16.0, 4.6, −30.3) | Finger-span center at the slot floor; bracket toward +X. A GPU's bracket inner face lands 1 mm past the rear edge (PCIe CEM Fig. 63). |
  | `snap_m2` | (−47.5, 3.1, −3.5) | M.2 card bottom at the socket; the card runs toward +X. |
  | `snap_m2_screw` | (32.5, 3.1, −3.5) | 2280 standoff top. The drive's own `snap_m2_screw` is 0.8 mm higher, on top of the card. |
  | `snap_sata_1` | (−78.2, 10.6, −94.0) | Top of a vertical SATA port; cable from +Y. |
  | `snap_sata_2` | (−94.8, 10.6, −95.1) | Same. |
  | `snap_sata_3` | (−78.2, 10.6, −121.8) | Same. |
  | `snap_sata_4` | (−94.8, 10.6, −121.8) | Same. |
  | `snap_24pin` | (−95.4, 11.1, 17.3) | Connector top; plug from +Y. |
  | `snap_cpu_8pin` | (57.3, 11.1, 138.6) | Connector top; plug from +Y. |
  | `snap_cpu_fan` | (−29.8, 8.1, 147.5) | Header top; plug from +Y. |

- **Test-fitted (no intersections):** `ram_starter` × 2, `cpu_starter`, `gpu_starter` and `storage_high`.
  - The GPU's cooler covers PCIE3_1, PCIE3 and part of PCIE4_1 from above. That's the same tight spacing as the real board.
- **F_PANEL (Dec 2):** the front-panel header is now a real 2 × 5 pin header (black 2.5 mm base, 9 gold 0.64 mm pins up to 8.5 mm; pin 10 is the key) instead of a solid block, with `snap_f_panel` on it.
- **Tris:** 11,124.
- **Fixes (2026-11-24):**
  - **Handedness.** The first upload was the mirror image of the real board: I/O on the right when the CPU end is up. The whole model was mirrored across glTF Z with `tools/mirror_y.py`, so every snap's glTF Z changed sign; the table above has the new values. The GPUs were mirrored with it, so they still fit and the cooler hangs away from the CPU.
  - **PCIe housings** are 0.9 mm lower (top at 11.95 mm). The GPUs' PCB shoulders sit 7.5 mm above the finger bottom and used to clip the slot ends.
  - Re-test-fitted with no intersections: `cpu_starter`, `ram_starter` × 2, `gpu_starter`, `gpu_mid`, `gpu_high` and `storage_high`.
- **Collision:** a box `board_starter-col` is kept in the `.blend` only. It spans X −104 to +106.5 mm, Y 0 to 40 mm, Z ±152.5 mm (glTF).
- **Material:** one material (`board_starter`), PBR, ORM packed, single-sided, opaque.
- **Downsizing:** textures are 2048², which only the boards are allowed. If the Quest frame rate needs it, make a 1024² version by downscaling the three PNGs (e.g. Godot import "Size Limit" 1024, or resize the files). The UVs need no change.
- **References:**
  - ASRock H110 Pro BTC+ spec page and manual.
  - Classroom photos.
  - PCIe CEM R4.0.
- **Credits:** all geometry and textures are original and procedural. No third-party assets, logos or trademarks.
