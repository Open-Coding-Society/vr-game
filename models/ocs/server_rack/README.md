# server_rack: 12U 19" open-frame rack on casters

- **Files:**
  - `server_rack.glb` (visual only)
  - `server_rack.blend` (source)
  - `server_rack_basecolor.png`, `server_rack_normal.png`, `server_rack_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`
- **Use:** parts list "Server rack" (Act 4 "Build a mini server rack"; Open World décor). It holds `server` and `patch_panel`.
- **Reference:** generic 4-post open-frame racks (web image search, Dec 1). No logos.
- **Build:** black powder-coated steel.
  - Four L-angle rails following EIA-310: 465.1 mm hole spacing, a 450 mm opening, and square 9.5 mm holes at 6.35 / 22.225 / 38.1 mm in each U. That is 12U = 533.4 mm of rail.
  - The front and rear rails are 600 mm apart.
  - 40 x 40 mm base and top frames, side braces, and four 50 mm swivel casters.
  - Overall about 530 W x 640 D x 703 H mm.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
- **Origin:** the floor, under the centre of the front rail plane. The front faces glTF +Z.
- **Snap empties** (glTF mm):

| Empty | Position | Use |
|---|---|---|
| `snap_u_1` … `_12` | (0, 120 + 44.45·(N−1), 0) | Front rail face, centre, bottom of U N (U1 at the bottom). Put the gear's `snap_rack` here |
| `snap_floor` | (0, 0, −300) | Floor centre |

- **Fit tests (Dec 1):** `server` at U1 and U6, and `patch_panel` at U12. The only contact is the ears lying flat on the rail fronts; with a 0.2 mm gap there is none. The gear clears the 450 mm opening and the 600 mm depth.
- **Tris:** 9,216
