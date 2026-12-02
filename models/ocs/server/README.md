# server: 1U 19" rack server

- **Files:**
  - `server.glb` (visual only)
  - `server.blend` (source)
  - `server_basecolor.png`, `server_normal.png`, `server_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`
- **Use:** parts list "Server" (Cloud acts 1 and 7: "servers run websites like our Flask backend"; Act 4 mini rack).
- **Reference:** generic short-depth 1U servers (web image search, Dec 1). No logos or text.
- **Size:** 434 W x 43.2 H x 610 D mm. The ears reach 482.6 mm, with EIA-310 slots at x ±232.55 and 6.35 / 38.1 mm up the U.
- **Front:**
  - Four 3.5" hot-swap carriers: perforated face, silver handle, release button and green activity LED.
  - Left ear: power button and two green status LEDs.
  - The top cover is a separate piece, with a release latch.
- **Rear:** 4x RJ45 plus a management RJ45, 2x USB-A, a blue VGA port, a low-profile PCIe slot cover, and two hot-swap PSUs.
  - Each PSU has a C14 inlet, a perforated fan grille, a handle and an orange touch-point release tab.
- **Real receptacles:** `cable_power` (C13), `cable_ethernet`, `cable_usb3` and `cable_usb_device` plug straight in.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
- **Origin:** `snap_rack`, on the rack-rail front plane (the ears' rear face), centred, at the bottom of the U. The front faces glTF +Z.
- **Pieces:** `_chassis`, `_cover`, `_ears`, `_leds`, `_carriers`, `_bayframe`, `_rear_io`, `_psus`.
- **Snap empties** (glTF mm). Port snaps have local +Y (glTF) pointing out of the port:

| Empty | Position | Use |
|---|---|---|
| `snap_rack` | (0, 0, 0) | Put on `server_rack` `snap_u_N` |
| `snap_power_in_1` / `_2` | (52 / 143, 22, −581.8) | `cable_power` `snap_end_b` (C13) |
| `snap_lan_1` … `_4`, `snap_lan_mgmt` | x −196 / −180 / −164 / −148, −124; y 22; z −582 | `cable_ethernet` `snap_end_a` |
| `snap_usb_1` / `_2` | (−96, 12 / 31, −582) | USB-A cable `snap_end_a` |
| `snap_vga` | (−62, 22, −582) | VGA (no cable model yet) |
| `snap_drive_1` … `_4` | front carriers (x ±152.25 / ±50.75) | Carrier pull points |
| `snap_power_button` | left ear | Press point |
| `snap_screw_1` … `_4` | (±232.55, 6.35 / 38.1, 3.0) | Rack screws. Local +Y points out of the front |

- **Fit tests (Dec 1):**
  - **Cables:** `cable_power` in both PSUs, and `cable_usb3` / `cable_usb_device` in the USB ports, are clean. `cable_ethernet` touches only the jack springs (designed).
  - **Rack:** in `server_rack` at `snap_u_1` and `snap_u_6`, the ears rest on the rails. With a 0.2 mm gap there is no other contact. The side studs clear the 450 mm rail opening, and the PSU handles end at 596, inside the 600 mm depth.
- **Tris:** 5,720
