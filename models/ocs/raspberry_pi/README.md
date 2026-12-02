# raspberry_pi: credit-card single-board computer (Pi 4 Model B layout)

- **Files:**
  - `raspberry_pi.glb` (visual only)
  - `raspberry_pi.blend` (source)
  - `raspberry_pi_basecolor.png`, `raspberry_pi_normal.png`, `raspberry_pi_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. It uses `tools/net_helpers.py` for the RJ45 jack.
- **Use:** parts list "Raspberry Pi" (Act 4 "Raspberry Pi cluster"; XR part later).
- **Reference:** the Pi 4 Model B mechanical drawing and web image search (Dec 1). Generic: no logos or printing.
- **Board:** 85 x 56 x 1.4 mm with 3 mm corners. Four 2.7 mm holes on a 58 x 49 mm grid, 3.5 mm in from the edges.
- **Ports and parts:**
  - **Short (+X) edge:** two stacked USB-A pairs (USB 3 blue at y 27, USB 2 black at y 9) and Gigabit RJ45 at y 45.75.
  - **Long (−Y) edge:** USB-C power at x 11.2, two micro-HDMI at 26.0 / 39.5, and an A/V jack at 54.0.
  - **Header:** 2x20 GPIO with gold pins.
  - **Chips:** SoC under a nickel heat-spreader, RAM, Wi-Fi can, and white DSI / CSI ribbon connectors.
  - **Underside:** microSD socket, with the card sticking out at the −X end.
- **The USB and RJ45 are real receptacles**, not painted openings:
  - The USB ports are 12.5 x 5.0 mm and 13 mm deep, with a tongue.
  - The RJ45 is the shared jack from `net_switch` and `pc_tower`.
  - `usb_stick`, `cable_usb3`, `cable_usb_device` and `cable_ethernet` plug straight in.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
- **Origin:** the PCB bottom-left corner (the drawing datum). The board runs along glTF +X and −Z.
- **Snap empties** (glTF mm). Port snaps have local +Z pointing out of the port. USB / USB-C / HDMI have local +Y up; RJ45 has local +Y down (latch), the same as `pc_tower`:

| Empty | Position | Use |
|---|---|---|
| `snap_usb_1` … `_4` | (87.9, 5.7 / 13.3, −27 / −9) | USB-A plug (cable `snap_end_a`, `usb_stick` `snap_plug`) |
| `snap_lan` | (87.7, 8.4, −45.75) | `cable_ethernet` `snap_end_a` |
| `snap_power` | (11.2, 3.0, 1.2) | USB-C power (no cable model yet) |
| `snap_hdmi_0` / `_1` | (26.0 / 39.5, 3.2, 1.2) | micro-HDMI (no cable model yet) |
| `snap_gpio` | (32.5, 3.9, −52.5) | GPIO header base centre |
| `snap_hole_1` … `_4` | the four holes, at the bottom face | Standoffs / cluster plate |

- **Fit test (Dec 1):**
  - `usb_stick` is clean in all four USB ports, and `cable_usb3` in `snap_usb_2`.
  - `cable_ethernet` in `snap_lan` touches only at the latch tab against the jack face. The `net_switch` and `pc_tower` jacks show the same contact.
- **Tris:** 2,836
