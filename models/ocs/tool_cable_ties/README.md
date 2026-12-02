# tool_cable_ties: cable-management consumables: nylon cable tie, fastened tie, velcro strap

- **Files:**
  - `tool_cable_ties.glb` (visual only)
  - `tool_cable_ties.blend` (source)
  - `tool_cable_ties_basecolor.png`, `tool_cable_ties_normal.png`, `tool_cable_ties_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. Shared helpers: `tools/geo_helpers.py`, `tools/simple_mats.py`.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up. Size: tie 200 x 4.8 x 1.2 mm (6 x 7.6 x 5 mm head, tail tapering to 2.2 mm); fastened loop round a 25 mm bundle; velcro 20 mm wide, 2 turns (about 200 mm).
- **Features:**
  - Three separate pieces, so the game can spawn the one it needs:
  - `tool_cable_ties_tie` is the straight tie, with its head at the origin.
  - `tool_cable_ties_tie_loop` is the same tie fastened round a 25 mm bundle, tail cut flush.
  - `tool_cable_ties_velcro` is the velcro strap.
  - Black nylon with a fine serration texture.
- **Nodes:** `tool_cable_ties` (root), with these pieces:
  - `tool_cable_ties_tie`
  - `_tie_loop`
  - `_velcro`
- **Snap empties** (glTF mm, relative to the root):

| Empty | Position | Use |
|---|---|---|
| `snap_tie_head` | (0, 5.0, 0) | Head of the straight tie (where the strap enters). |

- **Tris:** 892
- **Collision:** a `tool_cable_ties-col` box is kept in the `.blend` only.
- **Material:** one material (`tool_cable_ties`), PBR, opaque, single-sided.
- **Credits:** all geometry and textures are original and procedural. No brands or logos. Sizes come from manufacturer data (Hakko CHP-170, Brother PT-H110, standard 200 mm ties).
