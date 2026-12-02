# patch_panel: 19" 1U 24-port Cat6 patch panel

- **Files:**
  - `patch_panel.glb` (visual only)
  - `patch_panel.blend` (source)
  - `patch_panel_basecolor.png`, `patch_panel_normal.png`, `patch_panel_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. It uses `tools/net_helpers.py` for the jacks.
- **Use:** parts list "Patch panel" (rack décor, Open World).
- **Reference:** generic 1U 24-port panels (web image search, Dec 1). No logos or text.
- **Build:**
  - **Front plate:** black powder-coated steel, 482.6 x 44.45 x 1.6 mm. The ears follow EIA-310: 10 x 6.5 mm slots at x ±232.55 (465.1 mm spacing), 6.35 / 38.1 mm up the U.
  - **Jacks:** 24 RJ45 in 4 groups of 6 at 16 mm pitch, with plain white label strips above each group.
  - **Rear:** green jack PCBs, white punch-down blocks with blue pair ribs, and a cable-support bar on two arms, 100 mm deep.
- **Jacks:** the shared `net_switch` jack, so `cable_ethernet` `end_a` plugs straight in. The plate openings are 0.3 mm larger than the jacks.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
- **Origin:** `snap_rack`, the rear face of the plate (= the rack rails' front face), centred, at the bottom of the U. The panel faces glTF +Z.
- **Snap empties** (glTF mm):

| Empty | Position | Use |
|---|---|---|
| `snap_rack` | (0, 0, 0) | Put on `server_rack` `snap_u_N` |
| `snap_port_1` … `_24` | x −190 … +190, y 22, z 1.6 | `cable_ethernet` `snap_end_a`. Local +Y (glTF) points out of the front; latch down |
| `snap_screw_1` … `_4` | (±232.55, 6.35 / 38.1, 1.6) | Rack screws. Local +Y (glTF) points out of the front, as on the case screws |

- **Fit tests (Dec 1):**
  - **Ethernet:** `cable_ethernet` at ports 1, 13 and 24. The only contact is the jack springs on the plug contacts (designed, as on `net_switch`).
  - **Rack:** in `server_rack` at `snap_u_12`, the ears rest flat on the rail fronts. With a 0.2 mm gap there is no other contact.
- **Tris:** 9,460
