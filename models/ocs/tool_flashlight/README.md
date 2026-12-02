# tool_flashlight: compact LED flashlight

- **Files:**
  - `tool_flashlight.glb` (visual only)
  - `tool_flashlight.blend` (source)
  - `tool_flashlight_basecolor.png`, `tool_flashlight_normal.png`, `tool_flashlight_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. Shared helpers: `tools/geo_helpers.py`, `tools/net_helpers.py`, `tools/simple_mats.py`.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up. Size: 141 mm long, 32 mm head.
- **Features:**
  - Black anodised aluminium body with knurled grip bands and a pocket clip.
  - Lens recessed 3 mm, with a bright reflector cone behind it.
  - Domed rubber tail switch.
  - Attach a Godot SpotLight3D at `snap_beam` (local +Y = beam direction).
- **Nodes:** `tool_flashlight` (root), with these pieces:
  - `_body`
  - `_lens`
  - `_reflector`
  - `_switch`
- **Snap empties** (glTF mm, relative to the root):

| Empty | Position | Use |
|---|---|---|
| `snap_beam` | (0, 0, 0) | Lens centre; local +Y = beam direction. |
| `snap_grip` | (0, 0, -85.0) | Hand grip. |
| `snap_switch` | (0, 0, -143.0) | Tail switch. |

- **Tris:** 1,436
- **Collision:** a `tool_flashlight-col` box is kept in the `.blend` only.
- **Material:** one material (`tool_flashlight`), PBR, opaque, single-sided.
- **Credits:** all geometry and textures are original and procedural. No brands or logos. Sizes come from manufacturer data (UNI-T UT33, HT-568R and similar).
