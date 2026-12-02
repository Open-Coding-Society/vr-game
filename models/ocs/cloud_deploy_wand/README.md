# cloud_deploy_wand: Cloud tool, the deploy wand (stylized)

- **Files:**
  - `cloud_deploy_wand.glb` (visual only)
  - `cloud_deploy_wand.blend` (source)
  - `cloud_deploy_wand_basecolor.png`, `cloud_deploy_wand_normal.png`, `cloud_deploy_wand_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. Shared: `tools/cloud_style.py` (palette, low-poly helpers).
- **Use:** parts list "Cloud tools (virtual)": wave it to ship code to the servers.
- **Look:** an original stylized low-poly design, made to match the other three Cloud tools: a tapered soft white shaft with slate grip wraps, a navy pommel, an amber band, and a white low-poly cloud with a cyan up-arrow rising out of it. Flat shading and flat colours. No text or logos.
  - Reference: stylized sci-fi hand-tool game props (web image search, Dec 1) for the chunky, readable style. No design was copied.
- **Size:** hand-sized for VR, 330 mm long; grip about 31 mm across. Scale is real world, 1 unit = 1 m, glTF +Y up; it points along glTF +Y.
- **Pieces** (one material each): `cloud_deploy_wand_accent`, `cloud_deploy_wand_band`, `cloud_deploy_wand_body`, `cloud_deploy_wand_grip`, `cloud_deploy_wand_pommel`.
- **Snap empties** (glTF mm):

| Empty | Position | Use |
|---|---|---|
| `snap_grip` | (0, -35, 0) | Hand grip (attach to the controller) |
| `snap_tip` | (0, 242, 0) | Arrow tip |

- **Tris:** 684
