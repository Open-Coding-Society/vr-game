# power_strip: 6-outlet power strip

- **Files:**
  - `power_strip.glb` (visual only)
  - `power_strip.blend` (source)
  - `power_strip_basecolor.png`, `power_strip_normal.png`, `power_strip_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. Shared: `tools/geo_helpers.py`, `tools/simple_mats.py`.
- **Use:** parts list section 7, "Wall outlet or power strip". Act 1 "Plug in power and watch it boot", and the Open World power-on (Phase 8). It provides snaps for the wall power cable.
- **Build:** a generic US strip of about 290 x 54 x 38 mm, in white plastic. No logos.
  - Six NEMA 5-15R outlets on raised faces at 36 mm pitch, so plugs fit side by side. Each has dark blade slots (hot 6.3 mm, neutral 7.9 mm, 12.7 mm apart) and a dark ground hole with a flat, all 20 mm deep, so a real plug goes fully in (fit-tested with `cable_power`).
  - A lit red rocker switch (shown ON) and a push-reset breaker at the +X end.
  - A cord strain relief plus a 120 mm stub at the −X end; the game draws the rest of the cord.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
- **Origin:** the centre of the bottom. It lies flat on the floor or desk.
- **Facing:** the outlets face up. The ground holes are toward glTF +Z.
- **Pieces:** `power_strip_body`, `power_strip_switch`, `power_strip_breaker`, `power_strip_cord`.
- **Snap empties** (glTF mm, relative to the root):

| Empty | Position | Use |
|---|---|---|
| `snap_outlet_1` … `snap_outlet_6` | x = −117, −81, −45, −9, 27, 63; y 38.8, z −3.5 | Outlet face, centred between the blade slots. Local +Y (glTF) points out of the outlet, local −Z toward the ground hole. Put a power plug's mating-face snap here. |
| `snap_switch` | (121, 41, 0) | Rocker switch top, for the power-on interaction. Flip it about local X. |
| `snap_cord` | (−279, 14, 0) | End of the cord stub. Local +Y points along the cord; continue the wall cord from here. |

- **Tris:** 2,508
