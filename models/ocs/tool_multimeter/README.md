# tool_multimeter: handheld digital multimeter (UNI-T UT33 / Fluke 101 class)

- **Files:**
  - `tool_multimeter.glb` (visual only)
  - `tool_multimeter.blend` (source)
  - `tool_multimeter_basecolor.png`, `tool_multimeter_normal.png`, `tool_multimeter_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. Shared helpers: `tools/geo_helpers.py`, `tools/net_helpers.py`, `tools/simple_mats.py`.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up. Size: 150 x 75 x 38 mm body.
- **Features:**
  - Yellow rubber holster around a grey body.
  - LCD is its own piece (`_lcd`), so the game can drive the display texture.
  - Rotary dial is its own piece (`_dial`); rotate it about local Y (glTF) at `snap_dial`.
  - Jacks: COM, V/Ohm, 10 A.
  - Red and black probes (`_probe_red` / `_probe_black`) and their leads (`_lead_red` / `_lead_black`) are separate pieces; redraw the leads like the cables.
- **Nodes:** `tool_multimeter` (root), with these pieces:
  - `_holster`
  - `_body`
  - `_lcd`
  - `_dial`
  - `_probe_red`
  - `_probe_black`
  - `_lead_red`
  - `_lead_black`
- **Snap empties** (glTF mm, relative to the root):

| Empty | Position | Use |
|---|---|---|
| `snap_dial` | (0, 36.0, 8.0) | Dial centre, rotate about local +Y. |
| `snap_jack_a` | (18.0, 35.2, 53.0) | 10 A jack mouth. |
| `snap_jack_com` | (-18.0, 35.2, 53.0) | COM jack mouth. |
| `snap_jack_v` | (0, 35.2, 53.0) | V/Ohm jack mouth. |
| `snap_probe_black` | (82.5, 6.0, 40.0) | Black probe tip. |
| `snap_probe_red` | (62.5, 6.0, 40.0) | Red probe tip, local +Y out of the tip. |

- **Tris:** 2,872
- **Collision:** a `tool_multimeter-col` box is kept in the `.blend` only.
- **Material:** one material (`tool_multimeter`), PBR, opaque, single-sided.
- **Credits:** all geometry and textures are original and procedural. No brands or logos. Sizes come from manufacturer data (UNI-T UT33, HT-568R and similar).
