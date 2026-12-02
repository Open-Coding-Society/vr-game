# pc_tower: pre-built PC tower (closed), with back-panel ports as snaps

- **Files:**
  - `pc_tower.glb` (visual only)
  - `pc_tower.blend` (source)
  - `pc_tower_basecolor.png`, `pc_tower_normal.png`, `pc_tower_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. Shared: `tools/geo_helpers.py`, `tools/net_helpers.py`, `tools/simple_mats.py`.
  - It reuses `models/case/src_scripts/build_geo.py` and `build_mats.py` directly.
- **Use:** parts list section 7, "Pre-built PC tower". Act 1 ("Unbox the PC", connecting the monitor, keyboard, mouse, network and power: `scenes/setup_pc/props/tower.tscn`) and the network `pc.tscn`.
- **What it is:** the `case` model, closed, with these additions:
  - a steel left panel instead of glass;
  - a filled rear I/O shield;
  - a GPU bracket in slots 2–3;
  - the PSU's rear face.
  - Size, scale and origin are as for `case`: 230 x 463 x 478 mm body, origin at the floor centre, front facing glTF +Z.
  - The case's internal part snaps are removed, so nothing can be snapped inside a closed tower.
- **Rear ports:** each one is a real receptacle sized for this project's cables.
  - Fit-tested Dec 1 with `cable_usb_device`, `cable_usb3`, `cable_ethernet`, `cable_hdmi` and `cable_displayport` on their `snap_end_a`. The only contact is the RJ45 springs touching the plug contacts, which is designed.
  - A C13 power cord model doesn't exist yet, so `snap_power_in` isn't fit-tested.
- **Snap frames:** local +Y (glTF) points out of the port, toward the back.
  - USB and C14: local −Z (glTF) is up.
  - RJ45, HDMI and DP: local −Z (glTF) is down. That's the latch side, the narrow side and the chamfer side respectively.
  - These match the cables' plug frames, so put each cable's `snap_end_a` or `_b` directly on the port snap.

| Empty | Position (glTF mm) | Port |
|---|---|---|
| `snap_usb_1` … `snap_usb_4` | x 50.7 / 69.7, y 398.5 / 384.5, z −224.5 | Board USB-A (2 x 2) |
| `snap_lan` | (60.2, 362.5, −224.5) | RJ45, latch down, 8 gold springs |
| `snap_hdmi` / `snap_dp` | (60.2, 338.5 / 322.5, −224.5) | Board video (iGPU) |
| `snap_audio_1..3` | x 60.2, y 271.7 / 282.6 / 293.7 | 3.5 mm audio, stacked |
| `snap_gpu_dp_1..3`, `snap_gpu_hdmi` | x −9.6 / 12.5 / 34.5 / 56.5, y 217.0, z −224.5 | Graphics card outputs (use these for the monitor) |
| `snap_power_in` | (45.0, 60.8, −224.5) | PSU C14 inlet: power cord |
| `snap_psu_switch` | (69.0, 60.8, −226.0) | PSU rocker switch |
| `snap_power_button` | (−45.0, 481.0, 203.0) | Front power button (boot) |
| `snap_front_usb_1/2` | top front | Front USB |
| `snap_screw_l1/l2/r1/r2`, `snap_panel_left/right` | as `case` | Side panels |

- **Tris:** 4,752
