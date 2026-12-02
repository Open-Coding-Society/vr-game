# wifi_ap: ceiling / wall Wi-Fi 6 access point (PoE)

- **Files:**
  - `wifi_ap.glb` (visual only)
  - `wifi_ap.blend` (source)
  - `wifi_ap_basecolor.png`, `wifi_ap_normal.png`, `wifi_ap_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. It uses `tools/net_helpers.py` for the jack.
- **Use:** parts list "Wi-Fi access point" (Act 1: "gives wireless devices a way onto the wired network").
- **Reference:** generic PoE disc access points (web image search, Dec 1).
  - The look is generic: one small status LED, with no logo, no light ring and no text.
- **Build:**
  - **Body:** matte white plastic disc, 200 mm across and 40 mm tall, with a domed face.
  - **Back:** a 20 mm wide cable channel runs from the rim to the PoE RJ45 jack. A plugged-in `cable_ethernet` lies flat against the ceiling and leaves through the rim notch.
  - **Mounting plate:** a separate piece, 120 mm across and 4 mm thick, with 4 screw holes. The AP twists onto it.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
- **Origin:** the centre of the body's back face. The face points glTF +Y; for a ceiling, turn it face-down.
- **Pieces:** `wifi_ap_body`, `wifi_ap_jack`, `wifi_ap_led`, `wifi_ap_mount`.
- **Snap empties** (glTF mm):

| Empty | Position | Use |
|---|---|---|
| `snap_mount` | (0, −4, 0) | Mounting-plate face that goes on the ceiling / wall. Local +Y points into the ceiling |
| `snap_lan` | (0, 8, 59) | `cable_ethernet` `snap_end_a`. Local +Y points out of the jack, toward the rim; latch toward the back face |
| `snap_led` | (0, 39.6, −68) | Status LED |

- **Fit test (Dec 1):** `cable_ethernet` in `snap_lan`. The only contact is the jack springs and latch, the same designed contact as on `net_switch`. The plug and boot clear the channel walls and the body.
- **Tris:** 2,921
