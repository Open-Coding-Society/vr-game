# cloud_api_probe: Cloud tool, the API probe (stylized)

- **Files:**
  - `cloud_api_probe.glb` (visual only)
  - `cloud_api_probe.blend` (source)
  - `cloud_api_probe_basecolor.png`, `cloud_api_probe_normal.png`, `cloud_api_probe_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. Shared: `tools/cloud_style.py` (palette, low-poly helpers).
- **Use:** parts list "Cloud tools (virtual)": the Cloud version of the multimeter probe: touch an endpoint to test it.
- **Look:** an original stylized low-poly design, made to match the other three Cloud tools: a soft white pen-grip handle with slate grip rings, an amber status band, a navy collar, and a thin cyan shaft ending in a cyan crystal tip inside a cyan 'endpoint' ring held by three spokes. Flat shading and flat colours. No text or logos.
  - Reference: stylized sci-fi hand-tool game props (web image search, Dec 1) for the chunky, readable style. No design was copied.
- **Size:** hand-sized for VR, about 214 mm long; handle 28 mm across. Scale is real world, 1 unit = 1 m, glTF +Y up; it points along glTF +Y.
- **Pieces** (one material each): `cloud_api_probe_accent`, `cloud_api_probe_band`, `cloud_api_probe_body`, `cloud_api_probe_collar`, `cloud_api_probe_grip`.
- **Snap empties** (glTF mm):

| Empty | Position | Use |
|---|---|---|
| `snap_grip` | (0, 0, 0) | Hand grip (attach to the controller) |
| `snap_tip` | (0, 136, 0) | Crystal tip |

- **Tris:** 608
