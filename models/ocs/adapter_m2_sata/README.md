# adapter_m2_sata: M.2-to-SATA adapter (2.5" enclosure, the classroom's Sabrent)

- **Files:**
  - `adapter_m2_sata.glb` (visual only)
  - `adapter_m2_sata.blend` (source)
  - `adapter_m2_sata_basecolor.png`, `adapter_m2_sata_normal.png`, `adapter_m2_sata_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. It reuses `models/storage_starter/src_scripts/build_geo.py` for the shell and SATA receptacle.
- **Use:** parts list "M.2-to-SATA adapter" (classroom). Optional Act 2 task "Use an adapter".
- **Reference:** classroom photo `refs/classroom/sabrent_m2_sata_adapter.jpg`. Black shell with two blue swoosh bands. No logo or lettering.
- **Build:** the same 2.5" shell as `storage_starter`: 100 x 69.85 x 6.8 mm, SFF-8201 side M3 holes and the SATA data + power receptacle. As on the real unit, the lid is smooth; its 4 screws go in from the underside (`adapter_m2_sata_screws`). The SATA cables fit exactly as they do on `storage_starter`.
  - Inside, instead of an SSD board: a green adapter board with a SATA bridge chip, an M.2 M-key socket, and a 2280 standoff.
  - Real adapters like this take SATA-type M.2 cards (B+M key), not NVMe. The game can use that as a teaching point.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
- **Origin:** the connector end, at the bottom face, the same as `storage_starter`.
- **Pieces:** `adapter_m2_sata_case_bottom`, `adapter_m2_sata_case_top` (the lid: remove the 4 bottom screws, then lift it off), `adapter_m2_sata_screws`, `adapter_m2_sata_board`, `adapter_m2_sata_connector`.
- **Snap empties** (glTF mm):

| Empty | Position | Use |
|---|---|---|
| `snap_sata_data` / `snap_sata_power` | as `storage_starter` | SATA cable `snap_end_a` / `_b` |
| `snap_m2` | (12.5, 3.3, 0) | M.2 card root (finger edge, card runs +X, card bottom face), the same convention as the boards' `snap_m2_N` |
| `snap_m2_screw` | (92.5, 3.3, 0) | 2280 standoff top; the drive's own `snap_m2_screw` is 0.8 mm higher |

- **Fit test (Dec 1):** `storage_mid` on `snap_m2`, `cable_sata_data` and `cable_sata_power` on their snaps. The only contact is face contact, identical to `storage_starter`.
- **Tris:** 2,612
