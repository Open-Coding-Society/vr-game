# gpu_high: RTX 5090 Founders-Edition-style graphics card (High-end tier)

This is generic: no NVIDIA logos or text. The X front design is a simplified, original take on the FE look.

- **Files:**
  - `gpu_high.glb` (visual only)
  - `gpu_high.blend` (source)
  - `gpu_high_basecolor.png`, `gpu_high_normal.png`, `gpu_high_orm.png` (1024²)
  - previews
  - `src_scripts/build_geo.py` and `src_scripts/build_mats.py`
- **Scale:** real world, 1 unit = 1 m.
  - Card: 304 × 137 × about 40.8 mm, 2-slot (NVIDIA spec; 40 mm thick per LanOC).
  - Cooler: double flow-through. Two 105 mm fans on the front, with black fin stacks running through the full thickness behind them.
  - A compact center PCB with a separate finger strip.
- **Origin / snap point:** the PCIe x16 edge connector, same convention as the other GPUs. Bracket at +X, fans toward glTF −Z, +Y up.
- **PCIe position (verified):** the key notch is 59.05 mm from the inside of the I/O bracket (PCIe CEM R4.0, Figure 63), with the 11.65 mm short finger section on the bracket side. The bracket inner face is at glTF X = +89.05 mm; the fingers span ±42.6 mm around the origin. Fixed on 2026-11-24 (it was 34.5 mm before).
- **Handedness fix (2026-11-24):** this model was mirrored across glTF Z (`tools/mirror_y.py`) together with the boards. Before the fix, the boards and GPUs were mirror images of real hardware: the cooler pointed at glTF +Z, toward the CPU on a real-layout board. Now the cooler faces glTF −Z, so on the boards it hangs toward the bottom edge, away from the CPU, as in a real PC. The `.blend` and `.glb` are mirrored. `src_scripts/build_geo.py` builds the pre-mirror version and then calls `mirror_y()`.
- **Shroud lip (2026-11-24):** the bottom lip of the frame was raised from 6.0 to 9.0 mm above the finger bottom. It sat 1.5 mm below the PCB shoulder and hit the slot ends and latches on every board. Changed in the `.blend` only; the build script still makes the old lip.
- **Power:**
  - One **12V-2x6 (16-pin)** socket: a 2 × 6 grid of power cavities at 3.0 mm pitch plus a 4-pin sense block. It looks clearly different from the 8-pin.
  - The socket is recessed in a slot in the top rail and tilted 30° toward the tail. The direction and angle are not verified, because reviews only say "recessed and angled".
  - Power it with `cable_12v2x6` from `psu_high`'s `snap_12v2x6` (psu_high has a 12V-2x6 header since Dec 2).
  - Empty **`snap_power`** at the mating face, at glTF (−68.95, 125.8, −14.0) mm. Its local +Y points out of the socket, tilted 30° toward the tail (−X); the cable plugs in along −Y.
- **Nodes:** `gpu_high` (root), with each child a separate dissectible piece:
  - `_pcb`
  - `_heatsink` (fins, vapour chamber, heat pipes)
  - `_shroud` (frame with the X)
  - `_fan_1`, `_fan_2` (7 swept blades with an outer ring)
  - `_bracket`, `_ports` (DP, DP, HDMI, DP)
  - `_power_socket`
  - `snap_power`
- **Dec 2:** the parts' internal +24.55 mm node offset is now baked into the meshes, so every mesh node sits at the root with no translation. Nothing moved: the key notch is still 59.05 mm from the bracket and lines up with the slot key on all three boards (fit-tested again on board_starter / mid / high and, for gpu_starter, on `pcie_riser`).
- **Tris:** 9,428.
- **Collision:** a box `gpu_high-col` is kept in the `.blend` only. It spans X −214.95 to +100.45 mm, Y −8.0 to 137 mm, and glTF Z −36.8 to +4.0 mm.
- **Material:** one material (`gpu_high`), PBR, ORM packed, single-sided, opaque.
  - Dark gunmetal bead-blasted aluminum frame, with a lighter X.
  - Black fins and fans.
  - Nickel vapour chamber.
- **References:** NVIDIA spec page, Puget Systems, LanOC, Tom's Hardware, Digital Trends, Best Buy ("Dark Gun Metal"), and Gizmodo.
- **Credits:** all geometry and textures are original and procedural. No third-party assets, logos or trademarks.
