# usb_stick: USB flash drive

- **Files:**
  - `usb_stick.glb` (visual only)
  - `usb_stick.blend` (source)
  - `usb_stick_basecolor.png`, `usb_stick_normal.png`, `usb_stick_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`
- **Use:** parts list "USB stick" (classroom). It is a red flash drive with a steel swivel cover, as in the classroom photo. No text or logo.
- **Build:**
  - A standard USB-A plug: a 12.0 x 4.5 mm nickel shell that goes 11.5 mm into the port, with a black insert and gold contacts. It is the same plug as `cable_usb3` and `cable_usb_device`.
  - A red plastic body, 17 x 8 x 44.5 mm.
  - A U-shaped steel swivel cover, 19.2 mm wide. By default it is open, swung back along the body.
  - Overall about 57 x 19 x 10 mm closed (101 mm long with the cover open).
- **Swivel:** `usb_stick_swivel` has its origin on the pivot, at glTF (0, 38, 0) mm. To close the cover, rotate the node 180° about its local glTF Z axis; the end band then covers the plug tip by 2.1 mm.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
- **Origin:** the plug's mating face. +Y runs along the stick away from the port.
- **Snap empties** (glTF mm):

| Empty | Position | Use |
|---|---|---|
| `snap_plug` | (0, 0, 0) | Place on `pc_tower` `snap_usb_1` … `snap_usb_4` (or `mac_mini` USB snaps), the same as a USB cable's `snap_end_a` |
| `snap_swivel` | (0, 38, 0) | Pivot |
| `snap_grip` | (0, 25, 0) | Hand grip |

- **Fit test (Dec 1):** clean in all four `pc_tower` rear ports, `snap_usb_1` … `snap_usb_4`. The case's front USB ports (`snap_front_usb_1/2`) are flat textured openings with no cavity, so any USB plug there passes through solid geometry. The game should treat a stick plugged in there as visual only.
- **Tris:** 368
