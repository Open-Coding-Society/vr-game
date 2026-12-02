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
| PSU shelf rails | z 180 | Left side, x −380 to −170, with two cross rails under the PSU's ends. The Antec HCP-1300 lies at the front of the shelf with its long side to the front, as in the photos. |
| Fan bar | z 210 | Six 120 mm fans sit on top of it, edge to edge, between the posts. Each joint between fans has a yellow printed L bracket: one leg on the bar's front face, the other on the fan frames. |
| GPU rails | z 365 | Front, back and side rails. A riser rail runs across 94.5 mm behind the front face (glTF z +94.5), and the riser boards screw onto it. |
| Top front rail | z 485 | 8 bracket screw slots at 85 mm pitch, centred. The GPU bracket plates stand just behind this rail and their L-tabs lie on top of it, screwed into the slots. |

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
| `snap_psu_2` | (−355.5, 180, 107) | PSU shelf (Antec HCP-1300), PSU root (rear AC face) here. Rotated −90° about Y: the long side faces the front, the modular face points at the board (+X), and the rear face is 0.3 mm off the left posts. |
| `snap_gpu_1` … `snap_gpu_8` | x = −297.5, −212.5, −127.5, −42.5, 42.5, 127.5, 212.5, 297.5; y 485, z 189.8 | Bracket screw slot on the top front rail, under the card's L-tab. |
| `snap_gpu_rail_1` … `_8` | same x; y 365, z 94.5 | Top of the riser rail under each card. Put the `pcie_riser` board's mounting origin here; the card then goes on the riser's `snap_card`. |
| `snap_fan_1` … `snap_fan_6` | x = −300 … 300 (120 mm pitch); y 270, z −45 | Fan centre on its front face. Fans blow toward −Z, through the GPUs. |

- **GPU fit (re-checked Dec 2, vr-game #59):** each card stands upright, I/O bracket to the front. Its cooler faces glTF +X.
  - Pose: put `pcie_riser` on `snap_gpu_rail_N` and the card on the riser's `snap_card`. That is the same as the card's origin (its PCIe fingers) at `snap_gpu_N` + (0, −111, −95.3) mm, rotated −90° about Y.
  - The fingers sit 9 mm above the riser rail (the riser's seat: 6 mm standoffs + 1.6 mm board + 1.4 mm slot floor). The bracket plate stands 0.35 mm behind the top front rail and its L-tab lies 0.1 mm above the rail top, as on the classroom rig.
  - Before Dec 2 the cards and the HCP-1300 passed through the frame (the top front rail and the fan bar). Fixed by moving the riser rail 5.5 mm back and 1 mm up, re-centring the bracket slots under the tabs, and moving `snap_psu_2` to the front of the shelf.
  - Fit test: 8 `pcie_riser` + 8 `gpu_starter` (radiators and tubes left out, they hang on the rear posts), `psu_high` on `snap_psu_2` and `psu_mid` on `snap_psu_1`: no overlap between any two parts (171 pairs).
  - The 85 mm pitch leaves about 45 mm between 40 mm-thick cards.
  - Radiators: hang them on the rear posts (they run up to 1000 mm, as in the photos). The tubes reach.
- **Riser cables:** the GPUs sit on the frame, not in the board. Each card connects to the board through `pcie_riser`.
- **Tris:** see the parts list. About 2.4k, well under the 20k budget for large models.
- **Collision:** none exported. In Godot, use a few box shapes for the tray, shelf, GPU rails and posts.
