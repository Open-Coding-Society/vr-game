# net_router: Wi-Fi router, GL.iNet Flint 2 (GL-MT6000) class (the classroom's)

- **Files:**
  - `net_router.glb` (visual only)
  - `net_router.blend` (source)
  - `net_router_basecolor.png`, `net_router_normal.png`, `net_router_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. Shared helpers: `tools/geo_helpers.py`, `tools/net_helpers.py` (RJ45 / DC jack geometry), `tools/simple_mats.py`.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up. Size: 233 x 137 x 42 mm body (GL.iNet lists 233 x 137 x 53 including the antenna knuckles); antennas 158 mm.
- **Origin:** the centre of the bottom (it sits on the desk).
- **Facing:** the front faces glTF +Z, toward a viewer in front.
- **Features:**
  - Matte slate-charcoal faceted top with a raised centre strip of vent ribs (black slots), a blank logo plate and a blue status-LED bar (refs: glinet_router.jpg).
  - 4 fold-up antennas, each its own piece (`net_router_antenna_1` ... `_4`) with its origin on the hinge axis (rotate about local X). Default pose: tilted 10 degrees back.
  - Back: WAN (`snap_port_1`) and 5 LAN RJ45 jacks, open 16.5 mm deep with gold springs, sized to `cable_ethernet`'s plug (latch down); 12 V DC jack; reset pinhole.
  - USB 3.0 on the right side wall.
  - No logo text.
- **Ethernet convention:** shared with `cable_ethernet`. The RJ45 plug's origin is the jack-face plane when fully inserted, so `snap_end_a` / `snap_end_b` of the cable go straight onto `snap_port_N`.
- **LEDs:** the LED faces are bright base colour only. For a glow at runtime, give them an emissive material in Godot (energy about 2-3).
- **Nodes:** `net_router` (root), with these pieces:
  - `net_router_body`
  - `net_router_feet`
  - `net_router_antenna_1` ... `_4`
- **Snap empties** (glTF mm, relative to the root):

| Empty | Position | Use |
|---|---|---|
| `snap_port_1` | (76.5, 15.0, -68.5) | Jack face centre (port 1 = WAN); local +Y out of the jack, latch side down. |
| `snap_port_2` | (60.5, 15.0, -68.5) | Jack face centre (port 1 = WAN); local +Y out of the jack, latch side down. |
| `snap_port_3` | (44.5, 15.0, -68.5) | Jack face centre (port 1 = WAN); local +Y out of the jack, latch side down. |
| `snap_port_4` | (28.5, 15.0, -68.5) | Jack face centre (port 1 = WAN); local +Y out of the jack, latch side down. |
| `snap_port_5` | (12.5, 15.0, -68.5) | Jack face centre (port 1 = WAN); local +Y out of the jack, latch side down. |
| `snap_port_6` | (-3.5, 15.0, -68.5) | Jack face centre (port 1 = WAN); local +Y out of the jack, latch side down. |
| `snap_power` | (94.5, 15.0, -68.5) | DC jack face. |
| `snap_usb` | (117.2, 15.0, -20.0) | USB-A mouth on the right side (local +Y out). |

- **Tris:** 2,016
- **Collision:** a `net_router-col` box is kept in the `.blend` only.
- **Material:** one material (`net_router`), PBR, opaque, single-sided.
- **Credits:** all geometry and textures are original and procedural. No logos, text or third-party assets. References: classroom photos and the manufacturer specs above.
