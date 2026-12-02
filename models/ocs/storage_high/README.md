# storage_high: M.2 2280 NVMe PCIe 5.0 SSD (M-key), 4 TB class, with removable heatsink (High-end tier)

This is generic: no brand marks. The heatsink covers the board; with it removed, the bare chips show.

- **Files:**
  - `storage_high.glb` (visual only)
  - `storage_high.blend` (source)
  - `storage_high_basecolor.png`, `storage_high_normal.png`, `storage_high_orm.png` (1024²; the label's fine print needs it)
  - previews
  - built by the shared scripts `tools/build_m2.py` (HEATSINK=True) and `tools/build_m2_mats.py`
- **Scale:** real world, 1 unit = 1 m.
  - Card: 22 × 80 mm, PCB 0.8 mm thick.
  - Type 2280-S2-M: single-sided, 1.35 mm top-side component height.
- **Origin / snap point:** the connector end. That's the finger edge (x = 0), the center of the width, and the PCB bottom face. The card runs along glTF +X, +Y up.
- **M-key notch:** pins 59–66, centered −6.125 mm off the card center line. Seen from the top with the fingers toward you, it's on the right.
  - The game can reject B-key-only slots with this.
  - Gold fingers: 75 positions at 0.5 mm pitch per side (odd pins on top, even on the bottom).
- **Screw snap:** **`snap_m2_screw`** is at the far-end half-round notch center, glTF (80, 0.8, 0) mm, on the PCB top surface. Local +Y (glTF) is the screw axis; the screw goes in along −Y.
- **Nodes:** `storage_high` (root), with each child a separate dissectible piece:
  - `_pcb`, `_fingers` (gold pads + screw ground ring)
  - `_chips` (controller, DRAM, 2 × NAND, PMIC, inductor)
  - `_passives`, `_heatsink` (black anodized finned heatsink with thermal pad and clip lips; lifts off, x 4.0-76.5 so the fingers and screw stay free)
  - `snap_m2_screw`
- **Tris:** 3,328 (heatsink 1,320).
- **Collision:** a box `storage_high-col` is kept in the `.blend` only. Size 80 × 13.4 × 24 mm (X × Y × Z in Godot), spanning X 0 to 80, Y −0.6 to 12.8, Z ±12 mm.
- **Material:** one material (`storage_high`), PBR, ORM packed, single-sided, opaque.
- **References:**
  - PCI-SIG M.2 card form factor (2280-S2-M, 75-pin edge, M-key pins 59–66).
  - Wikipedia M.2 and pinouts.ru.
  - Typical Gen5 SSD layouts; Gen5 heatsink proportions (Crucial T705 review via KitGuru and LANOC).
- **Credits:** all geometry and textures are original and procedural. No third-party assets, logos or trademarks.
