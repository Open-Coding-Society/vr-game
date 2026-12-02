# rig_frame: open-air 8-GPU frame (the classroom rig)

- **Files:**
  - `rig_frame.glb` (visual only)
  - `rig_frame.blend` (source)
  - `rig_frame_basecolor.png`, `rig_frame_normal.png`, `rig_frame_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. Shared helpers: `tools/geo_helpers.py`, `tools/simple_mats.py`.
- **References:** classroom photos rig_front_full.jpg, rig_front_left.jpg and rig_ssd_evga850p2_yellow_fan_mounts.jpg. The model is generic, with no brand.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
  - Main box: 760 W x 410 D x 485 H mm (470 mm of frame on 15 mm feet).
  - The two rear posts rise to 1000 mm and carry a top cross rail.
- **Origin:** the centre of the bottom of the feet. It stands on the desk or floor.
- **Facing:** the front (GPU bracket slots, board I/O) faces glTF +Z.
- **Build:** black 20 x 20 mm aluminium extrusion. The tiers are measured from the photos:

| Tier | Height (top) | What sits there |
|---|---|---|
| Bottom tray | z 35 | Motherboard centred, I/O to the front; EVGA 850 P2 at the front right. Three cross members. |
| PSU shelf rails | z 180 | Left side, x −380 to −170. The Antec HCP-1300 lies with its long side to the front. |
| Fan bar | z 210 | Six 120 mm fans sit on top of it, edge to edge, between the posts. Each joint between fans has a yellow printed L bracket: one leg on the bar's front face, the other on the fan frames. |
| GPU rails | z 364 | Front, back and side rails. A riser rail runs across 100 mm behind the front face (glTF z +100), and the riser boards screw onto it. |
| Top front rail | z 485 | 8 bracket screw slots at 85 mm pitch, centred. The GPU I/O brackets screw in here. |

- **Nodes:** `rig_frame` (root), with these pieces:
  - `rig_frame_extrusions`
  - `rig_frame_fan_mounts` (yellow PLA)
  - `rig_frame_fans` (black frames, charcoal blades)
  - `rig_frame_feet`
- **Snap empties** (glTF mm, relative to the root):

| Empty | Position | Use |
|---|---|---|
| `snap_board` | (0, 35, 0) | Motherboard standoff plane, centred. The board's I/O faces +Z. |
| `snap_psu_1` | (260, 35, 105) | Bottom right PSU (EVGA 850 P2), on the tray. |
| `snap_psu_2` | (−270, 180, 0) | PSU shelf (Antec HCP-1300). Rotated 90° about Y, so the PSU's long side faces the front. |
| `snap_gpu_1` … `snap_gpu_8` | x = −297.5, −212.5, −127.5, −42.5, 42.5, 127.5, 212.5, 297.5; y 485, z 195 | GPU I/O bracket slot on the top front rail. Put the card's bracket screw point here. |
| `snap_gpu_rail_1` … `_8` | same x; y 364, z 100 | Top of the riser rail under each card. Put the `pcie_riser` board's mounting origin here. |
| `snap_fan_1` … `snap_fan_6` | x = −300 … 300 (120 mm pitch); y 270, z −45 | Fan centre on its front face. Fans blow toward −Z, through the GPUs. |

- **GPU fit (checked with `gpu_starter`, Dec 1):** each card stands upright, I/O bracket to the front. Its cooler faces glTF +X.
  - Pose: the card's origin (its PCIe fingers) goes at `snap_gpu_N` + (0, −112, −95) mm, rotated −90° about Y.
  - In that pose the bracket tab rests on the top front rail and the fingers sit 9 mm above the riser rail. That is the riser's seat height: 6 mm standoffs + 1.6 mm board + 1.4 mm slot floor.
  - The 85 mm pitch leaves about 45 mm between 40 mm-thick cards.
  - Radiators: hang them on the rear posts (they run up to 1000 mm, as in the photos). The tubes reach.
- **Riser cables:** the GPUs sit on the frame, not in the board. Each card connects to the board through `pcie_riser`.
- **Tris:** see the parts list. About 2.4k, well under the 20k budget for large models.
- **Collision:** none exported. In Godot, use a few box shapes for the tray, shelf, GPU rails and posts.
