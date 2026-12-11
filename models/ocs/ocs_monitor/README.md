# ocs_monitor: 24" OCS desk monitor on a fixed stand

- **Files:**
  - `ocs_monitor.glb` (visual only)
  - `ocs_monitor.blend` (source)
  - `ocs_monitor_basecolor.png`, `ocs_monitor_normal.png`, `ocs_monitor_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. Shared: `tools/geo_helpers.py`, `tools/simple_mats.py`, `tools/wordmark.py`.
- **Reference:** a generic 24" 16:9 office monitor. Panel 541 W x 322 H mm, active area 527 x 296 mm, about 42 mm deep at the housing. Height 422 mm on a 230 x 170 mm base. The OCS wordmark on the chin is real geometry, made from Blender's bundled Bfont. No other logos.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
- **Origin:** the centre of the base, on the desk.
- **Facing:** the screen faces glTF +Z, toward the user. The ports face −Z.
- **Pieces:**
  - `ocs_monitor_panel`: matte black slab and thin bezel.
  - `ocs_monitor_housing`: rear electronics bulge, with the port cut-outs.
  - `ocs_monitor_ports`: HDMI receptacle and IEC C14 inlet. These are the same geometry as `pc_tower`.
  - `ocs_monitor_neck`, `ocs_monitor_base`, `ocs_monitor_feet`: the stand.
  - `ocs_monitor_button`, `ocs_monitor_led`: power button under the chin and a white status LED.
  - `ocs_monitor_logo`: warm white OCS wordmark.
  - **`ocs_monitor_screen`**: one quad (2 tris) with its own material `ocs_monitor_screen`, not part of the atlas. UVs run 0..1, with u to the viewer's right and v up. To show something on it, set a texture or ViewportTexture on that material, or replace the surface material on the mesh. It sits 0.3 mm in front of the panel and 0.7 mm behind the bezel, so it does not z-fight.
- **Cables:**
  - `cable_hdmi` goes on `snap_hdmi`.
  - `cable_power`: its C13 end (`snap_end_b`) goes on `snap_power_in`.
- **Snap empties** (glTF mm, relative to the root):

| Empty | Position | Use |
|---|---|---|
| `snap_screen` | (0, 267.0, 9.3) | Centre of the screen surface. Local +Y (glTF) points out of the screen. Anchor point for a UI panel. |
| `snap_hdmi` | (−110.0, 190.0, −32.0) | HDMI input. Local +Z points out of the port. |
| `snap_power_in` | (120.0, 190.0, −32.0) | C14 power inlet. Local +Z points out of the port. |
| `snap_power_button` | (239.0, 98.5, 3.5) | Power button under the chin, on the right. Press up. |

- **Tris:** 1,106 (screen quad included)
