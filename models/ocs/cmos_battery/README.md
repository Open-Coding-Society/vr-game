# cmos_battery: CR2032 coin cell (the motherboard's CMOS battery)

- **Files:**
  - `cmos_battery.glb` (visual only)
  - `cmos_battery.blend` (source)
  - `cmos_battery_basecolor.png`, `cmos_battery_normal.png`, `cmos_battery_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`
- **Use:** parts list "CMOS battery". Optional "Reset the CMOS" task: pull the cell out of its holder, then put it back.
- **Build:** a stainless-steel coin cell with the + side up. A real CR2032 is 20.0 x 3.2 mm. This one is 20.24 x 3.3 mm, so that when seated it completely covers the cell that is built into each board. With this cell pulled out, the board's own cell reads as the empty holder. The bottom (−) face is a duller steel. No printing.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
- **Origin:** the centre of the bottom face.
- **Snap:** `snap_grip` (top centre, 3.3 mm).
- **Seat positions** (glTF mm, in each board's root frame; place the battery origin here with no rotation):

| Board | Seat |
|---|---|
| `board_starter` | (−84, 1.6, −24) |
| `board_mid` | (23.5, 1.6, −58.7) |
| `board_high` | (92.2, 1.6, −113.3) |

- **Fit test (Dec 1):** on all three boards the cell covers the board's built-in cell completely. The only contacts are the bottom face resting on the PCB, and the holder's side clip at −X, which overlaps the wall as the real retaining clip does. Both are designed.
- **Tris:** 316
