# mac_mini: Mac mini (unibody, Late 2014 class), the classroom's computers

- **Files:**
  - `mac_mini.glb` (visual only)
  - `mac_mini.blend` (source)
  - `mac_mini_basecolor.png`, `mac_mini_normal.png`, `mac_mini_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. Shared helpers: `tools/geo_helpers.py`, `tools/net_helpers.py` (RJ45 / DC jack geometry), `tools/simple_mats.py`.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up. Size: 197 x 197 x 36 mm (Apple tech specs).
- **Origin:** the centre of the bottom (it sits on the desk).
- **Facing:** the front faces glTF +Z, toward a viewer in front.
- **Features:**
  - Bead-blasted aluminium unibody with 30 mm corner radii and soft top/bottom fillets, on a round black base with a black exhaust band under the ports (refs: mac_minis_table.jpg).
  - No Apple logo (generic).
  - Back, left to right as seen from behind: power button (on the corner), C7 power inlet, Gigabit Ethernet (open 16.5 mm jack with gold springs, sized to `cable_ethernet`), HDMI, 2 x Thunderbolt, 4 x USB 3, SDXC slot, audio in, headphone.
  - White status LED on the front.
- **Ethernet convention:** shared with `cable_ethernet`. The RJ45 plug's origin is the jack-face plane when fully inserted, so `snap_end_a` / `snap_end_b` of the cable go straight onto `snap_port_N`.
- **LEDs:** the LED faces are bright base colour only. For a glow at runtime, give them an emissive material in Godot (energy about 2-3).
- **Nodes:** `mac_mini` (root), with these pieces:
  - `mac_mini_body`
  - `mac_mini_ports` (port tongues, springs, pins)
  - `mac_mini_base`
  - `mac_mini_details` (button, LED)
- **Snap empties** (glTF mm, relative to the root):

| Empty | Position | Use |
|---|---|---|
| `snap_hdmi` | (32.5, 14.2, -98.5) | HDMI mouth. |
| `snap_port_1` | (52.5, 13.4, -98.5) | Ethernet jack face; local +Y out of the jack, latch side down. |
| `snap_power` | (72.5, 13.4, -98.5) | Power inlet face. |
| `snap_thunderbolt_1` | (14.5, 14.2, -98.5) | Thunderbolt mouths. |
| `snap_thunderbolt_2` | (2.5, 14.2, -98.5) | Thunderbolt mouths. |
| `snap_usb_1` | (-15.5, 13.4, -98.5) | USB mouths. |
| `snap_usb_2` | (-29.5, 13.4, -98.5) | USB mouths. |
| `snap_usb_3` | (-43.5, 13.4, -98.5) | USB mouths. |
| `snap_usb_4` | (-57.5, 13.4, -98.5) | USB mouths. |

- **Tris:** 1,720
- **Collision:** a `mac_mini-col` box is kept in the `.blend` only.
- **Material:** one material (`mac_mini`), PBR, opaque, single-sided.
- **Credits:** all geometry and textures are original and procedural. No logos, text or third-party assets. References: classroom photos and the manufacturer specs above.
