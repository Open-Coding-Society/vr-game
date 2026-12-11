# ocs_keyboard: full size OCS keyboard (104 key ANSI)

- **Files:**
  - `ocs_keyboard.glb` (visual only)
  - `ocs_keyboard.blend` (source)
  - `ocs_keyboard_basecolor.png`, `ocs_keyboard_normal.png`, `ocs_keyboard_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. Shared: `tools/geo_helpers.py`, `tools/simple_mats.py`, `tools/wordmark.py`.
- **Reference:** a generic full size membrane keyboard: 442 L x 140 W mm, 18 mm high at the front to 28 mm at the back. Standard 19.05 mm key pitch. Full ANSI layout with F row, nav cluster and numpad. The keycaps have no legends. The OCS wordmark above the numpad is real geometry, made from Blender's bundled Bfont. Three green lock LEDs.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
- **Origin:** the centre of the bottom. It sits on the desk.
- **Facing:** the spacebar edge faces glTF +Z, toward the user. The cable exits at the back (−Z).
- **Pieces:**
  - `ocs_keyboard_body`: wedge case.
  - `ocs_keyboard_keys`: all 104 caps in one mesh.
  - `ocs_keyboard_leds`: the three lock LEDs.
  - `ocs_keyboard_logo`: warm white OCS wordmark.
  - `ocs_keyboard_feet`: rubber strips and pads.
- **Cable:** `cable_usb_device`. Put its `snap_end_b` (the device grommet) on `snap_cable`. Its `snap_end_a` is the USB-A plug for a PC or Mac mini USB port.
- **Snap empties** (glTF mm, relative to the root):

| Empty | Position | Use |
|---|---|---|
| `snap_cable` | (0, 12.0, −70.0) | Back-centre cable exit. Local +Z points out of the back. |
| `snap_grip_l` / `snap_grip_r` | (∓120.0, 36.0, 0) | Two-hand carry points above the case. |

- **Tris:** 1,712
