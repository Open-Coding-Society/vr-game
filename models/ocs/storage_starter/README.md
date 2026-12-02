# storage_starter: 2.5" SATA SSD, Samsung 860 EVO style (Starter tier, as in the classroom rig)

This is generic: no Samsung logo, text or orange stripe. The label is illegible print, barcodes and a 2D code.

- **Files:**
  - `storage_starter.glb` (visual only)
  - `storage_starter.blend` (source)
  - `storage_starter_basecolor.png`, `storage_starter_normal.png`, `storage_starter_orm.png` (1024²)
  - previews
  - `src_scripts/` (shared helpers are in `tools/`)
- **Scale:** real world, 1 unit = 1 m.
  - Drive: 100 × 69.85 × 6.8 mm (860 EVO spec).
  - Side M3 mounting holes at 14.0 and 90.6 mm from the connector end (SFF-8201).
- **Origin / snap point:** the connector end. That's the center of the end face's width, at the bottom face plane. The drive lies flat, +Y up, length along glTF +X.
- **SATA sockets:** data (7-pin) and power (15-pin), each with its L-key at the outer end.
  - **`snap_sata_data`** at glTF (0, 3.15, −4.58) mm.
  - **`snap_sata_power`** at glTF (0, 3.15, 14.48) mm.
  - On both, local +Y (glTF) points out of the drive (−X), so the cable plugs in along −Y.
  - Not verified: the segment widths and side offset, which are estimated from the classroom photo.
- **Nodes:** `storage_starter` (root), with each child a separate dissectible piece:
  - `_case_bottom`, `_case_top` (lid with 4 recessed screws)
  - `_pcb` (controller, DRAM, 2 × NAND)
  - `_connector`
  - the two snaps
- **Tris:** 3,184.
- **Collision:** a box `storage_starter-col` is kept in the `.blend` only. Size 100 × 6.8 × 69.85 mm (X × Y × Z in Godot), spanning X 0 to 100 mm and glTF Z ±34.925 mm.
- **Material:** one material (`storage_starter`), PBR, ORM packed, single-sided, opaque.
- **References:**
  - Classroom photos of the 860 EVO in the rig.
  - Samsung 860 EVO spec.
  - SNIA SFF-8201 (2.5" drive form factor).
  - SATA-IO spec.
- **Credits:** all geometry and textures are original and procedural. No third-party assets, logos or trademarks.
