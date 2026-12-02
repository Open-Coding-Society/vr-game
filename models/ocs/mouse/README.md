# mouse: wired optical mouse (classroom)

- **Files:**
  - `mouse.glb` (visual only)
  - `mouse.blend` (source)
  - `mouse_basecolor.png`, `mouse_normal.png`, `mouse_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. Shared: `tools/geo_helpers.py`, `tools/simple_mats.py`.
- **Reference:** a generic wired optical mouse, Dell MS116 class: 113.6 L x 61.1 W x 36 H mm, ambidextrous. No logos.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
- **Origin:** the centre of the bottom. It sits on the desk mat.
- **Facing:** the buttons and cable exit point glTF −Z, away from the user.
- **Pieces:**
  - `mouse_body`: matte black lofted shell, with the hump toward the rear.
  - `mouse_button_l`, `mouse_button_r`: separate shells for the click animation.
  - `mouse_wheel`: grey rubber, about 4 mm proud of the buttons.
  - `mouse_feet`: two PTFE pads.
- **Cable:** `cable_usb_device`. Put its `snap_end_b` (the device grommet) on `snap_cable`. Its `snap_end_a` is the USB-A plug for a PC or Mac mini USB port.
- **Snap empties** (glTF mm, relative to the root):

| Empty | Position | Use |
|---|---|---|
| `snap_cable` | (0, 7.0, −56.8) | Front-centre cable exit. Local +Y (glTF) points out of the front. |
| `snap_grip` | (0, 36.0, 17.0) | Palm on top of the hump: the hand grab point. |
| `snap_click_l` / `snap_click_r` | (∓15.0, 31.8, −5.7) | Button pivots at the rear edge of each button. Rotate a few degrees about local X to click. |

- **Tris:** 2,320
