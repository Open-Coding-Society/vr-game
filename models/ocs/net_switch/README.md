# net_switch: 8-port gigabit desktop switch, Netgear ProSafe GS108 class (the classroom's)

- **Files:**
  - `net_switch.glb` (visual only)
  - `net_switch.blend` (source)
  - `net_switch_basecolor.png`, `net_switch_normal.png`, `net_switch_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. Shared helpers: `tools/geo_helpers.py`, `tools/net_helpers.py` (RJ45 / DC jack geometry), `tools/simple_mats.py`.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up. Size: 158 x 101 x 27 mm (Netgear lists 158 x 102 x 27).
- **Origin:** the centre of the bottom (it sits on the desk).
- **Facing:** the front faces glTF +Z, toward a viewer in front.
- **Features:**
  - Navy-blue metal case with a lid seam across the top, as in the classroom photo (refs: netgear_gs108_switch.jpg).
  - 8 RJ45 jacks on the FRONT, 14 mm pitch. Each is open 16.5 mm deep with 8 gold contact springs, sized to `cable_ethernet`'s plug (latch down).
  - Two LEDs above each port (green link + amber speed) and a power LED at the far left.
  - 12 V DC jack (5.5/2.1 barrel) and a lock slot on the back. Four rubber feet.
  - No logo or text.
- **Ethernet convention:** shared with `cable_ethernet`. The RJ45 plug's origin is the jack-face plane when fully inserted, so `snap_end_a` / `snap_end_b` of the cable go straight onto `snap_port_N`.
- **LEDs:** the LED faces are bright base colour only. For a glow at runtime, give them an emissive material in Godot (energy about 2-3).
- **Nodes:** `net_switch` (root), with these pieces:
  - `net_switch_case`
  - `net_switch_lid`
  - `net_switch_panels` (jacks, LEDs, DC jack)
  - `net_switch_feet`
- **Snap empties** (glTF mm, relative to the root):

| Empty | Position | Use |
|---|---|---|
| `snap_port_1` | (-47.0, 10.7, 50.5) | Jack face centre; local +Y (glTF) out of the jack, latch side down. Put `cable_ethernet`'s `snap_end_a` / `_b` here. |
| `snap_port_2` | (-33.0, 10.7, 50.5) | Jack face centre; local +Y (glTF) out of the jack, latch side down. Put `cable_ethernet`'s `snap_end_a` / `_b` here. |
| `snap_port_3` | (-19.0, 10.7, 50.5) | Jack face centre; local +Y (glTF) out of the jack, latch side down. Put `cable_ethernet`'s `snap_end_a` / `_b` here. |
| `snap_port_4` | (-5.0, 10.7, 50.5) | Jack face centre; local +Y (glTF) out of the jack, latch side down. Put `cable_ethernet`'s `snap_end_a` / `_b` here. |
| `snap_port_5` | (9.0, 10.7, 50.5) | Jack face centre; local +Y (glTF) out of the jack, latch side down. Put `cable_ethernet`'s `snap_end_a` / `_b` here. |
| `snap_port_6` | (23.0, 10.7, 50.5) | Jack face centre; local +Y (glTF) out of the jack, latch side down. Put `cable_ethernet`'s `snap_end_a` / `_b` here. |
| `snap_port_7` | (37.0, 10.7, 50.5) | Jack face centre; local +Y (glTF) out of the jack, latch side down. Put `cable_ethernet`'s `snap_end_a` / `_b` here. |
| `snap_port_8` | (51.0, 10.7, 50.5) | Jack face centre; local +Y (glTF) out of the jack, latch side down. Put `cable_ethernet`'s `snap_end_a` / `_b` here. |
| `snap_power` | (59.0, 10.7, -50.5) | DC jack face (local +Y out). |

- **Tris:** 2,448
- **Collision:** a `net_switch-col` box is kept in the `.blend` only.
- **Material:** one material (`net_switch`), PBR, opaque, single-sided.
- **Credits:** all geometry and textures are original and procedural. No logos, text or third-party assets. References: classroom photos and the manufacturer specs above.
