# cloud_database_lens: Cloud tool, the database lens (stylized)

- **Files:**
  - `cloud_database_lens.glb` (visual only)
  - `cloud_database_lens.blend` (source)
  - `cloud_database_lens_basecolor.png`, `cloud_database_lens_normal.png`, `cloud_database_lens_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. Shared: `tools/cloud_style.py` (palette, low-poly helpers).
- **Use:** parts list "Cloud tools (virtual)": look through it to see the tables inside a database.
- **Look:** an original stylized low-poly design, made to match the other three Cloud tools: a magnifier whose handle is a stack of three white 'database disks' (the classic cylinder icon) with cyan bands, a navy end cap, a soft white frame ring and a pale-cyan lens. Flat shading and flat colours. No text or logos.
  - Reference: stylized sci-fi hand-tool game props (web image search, Dec 1) for the chunky, readable style. No design was copied.
- **Size:** hand-sized for VR, about 205 mm long; lens 100 mm across; handle 34 mm across. Scale is real world, 1 unit = 1 m, glTF +Y up; it has the lens looking along glTF -Z.
- **Pieces** (one material each): `cloud_database_lens_accent`, `cloud_database_lens_body`, `cloud_database_lens_cap`, `cloud_database_lens_lens`.
- **Snap empties** (glTF mm):

| Empty | Position | Use |
|---|---|---|
| `snap_grip` | (0, -10, 0) | Hand grip (attach to the controller) |
| `snap_lens` | (0, 95, 0) | Lens centre. Local +Y (glTF) points the viewing direction |

- **Tris:** 608
