# hdd: 3.5" SATA hard drive

- **Files:**
  - `hdd.glb` (visual only)
  - `hdd.blend` (source)
  - `hdd_basecolor.png`, `hdd_normal.png`, `hdd_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`
- **Use:** parts list "Hard drive (HDD)".
- **Reference:** generic desktop drive (web image search, Dec 1). Die-cast aluminium base, brushed steel top cover with the spindle and actuator screws, perimeter screws, a plain white label (no text), and a dark green PCB underneath. No logos.
- **Size:** SFF-8301, 147.0 x 101.6 x 26.1 mm.
  - **Side mounting holes:** 3 per side, 6.35 mm up, at 28.5 / 70.4 / 130.0 mm from the front (far) end.
  - **Bottom holes:** 4, at 41.28 and 85.73 mm from the front, 3.18 mm in from the sides.
- **SATA:** the same receptacle (blade height, base, data / power layout) as `storage_starter`, so `cable_sata_data` and `cable_sata_power` (`end_a`) plug in exactly as they do there. The end wall is notched 13.5 mm high so the plug shells clear it.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
- **Origin:** connector-end centre, on the bottom face. The drive runs along glTF +X.
- **Pieces:** `hdd_base`, `hdd_holes`, `hdd_cover`, `hdd_label`, `hdd_pcb`, `hdd_connector`.
- **Snap empties** (glTF mm):

| Empty | Position | Use |
|---|---|---|
| `snap_sata_data` / `snap_sata_power` | (0, 3.15, 7.3 / 26.35) | SATA cable `snap_end_a`. Local +Y points out of the drive (−X) |
| `snap_bay` | (73.5, 0, 0), turned 180° about Y | Put this on case `snap_drive_N`. The connector end then faces case +X, toward the cable space |
| `snap_grip` | (73.5, 26.1, 0) | Hand grip |

- **Fit tests (Dec 1):**
  - **SATA cables:** the only contact is the plug face lying flat against the drive end and receptacle, the same designed contact as `storage_starter`.
  - **Case bay:** the drive fits the cage, with 13.9 mm between the two drives. However, the case's cage is only 165 mm inside, and the drive plus SATA plugs need about 167 mm. With the cables on, the plugs pass through the cage's +X wall. That needs a case change (an opening in that wall, or the wall moved out to the tray). It is reported to Main managment; the case was not modified.
- **Tris:** 3,576
