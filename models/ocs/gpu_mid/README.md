# gpu_mid: dual-fan RTX 4060 Ti-class graphics card (Mid tier)

The proportions follow the MSI RTX 4060 Ti VENTUS 2X BLACK. It is generic: no MSI or NVIDIA logos or text.

- **Files:**
  - `gpu_mid.glb` (visual only)
  - `gpu_mid.blend` (source)
  - `gpu_mid_basecolor.png`, `gpu_mid_normal.png`, `gpu_mid_orm.png` (1024²)
  - previews
  - `src_scripts/build_geo.py` and `src_scripts/build_mats.py` (shared bake tools are in `tools/`)
- **Scale:** real world, 1 unit = 1 m.
  - Card: 199 × 120 × 42 mm, dual slot (MSI datasheet).
  - Short 172 mm PCB with a flow-through backplate cut-out.
- **Origin / snap point:** the PCIe x16 edge connector, same convention as `gpu_starter`. That's the bottom of the gold fingers, the center of the finger span, and the PCB mid-plane. Bracket at +X, cooler toward glTF −Z, +Y up.
- **PCIe position (verified):** the key notch is 59.05 mm from the inside of the I/O bracket (PCIe CEM R4.0, Figure 63), with the 11.65 mm short finger section on the bracket side. The bracket inner face is at glTF X = +89.05 mm; the fingers span ±42.6 mm around the origin. Fixed on 2026-11-24 (it was 34.5 mm before).
- **Handedness fix (2026-11-24):** this model was mirrored across glTF Z (`tools/mirror_y.py`) together with the boards. Before the fix, the boards and GPUs were mirror images of real hardware: the cooler pointed at glTF +Z, toward the CPU on a real-layout board. Now the cooler faces glTF −Z, so on the boards it hangs toward the bottom edge, away from the CPU, as in a real PC. The `.blend` and `.glb` are mirrored. `src_scripts/build_geo.py` builds the pre-mirror version and then calls `mirror_y()`.
- **Power:**
  - One **8-pin PCIe** socket at the PCB tail, on the top edge.
  - Empty **`snap_power`** at the socket top, at glTF (−68.95, 118.15, −5.8) mm. Its local +Y points out of the socket, so the cable plugs in along −Y.
- **Nodes:** `gpu_mid` (root), with each child a separate dissectible piece:
  - `_pcb`, `_backplate`
  - `_heatsink` (64 aluminum fins, 4 heat pipes)
  - `_shroud`, `_fan_1`, `_fan_2` (10-blade fans with paired tip links)
  - `_bracket`, `_ports` (DP, DP, HDMI, DP)
  - `_power_socket`
  - `snap_power`
- **Dec 2:** the parts' internal +24.55 mm node offset is now baked into the meshes, so every mesh node sits at the root with no translation. Nothing moved: the key notch is still 59.05 mm from the bracket and lines up with the slot key on all three boards (fit-tested again on board_starter / mid / high and, for gpu_starter, on `pcie_riser`).
- **Tris:** 8,392.
- **Collision:** a box `gpu_mid-col` is kept in the `.blend` only. It spans X −109.95 to +100.45 mm, Y −8.0 to 120 mm, and glTF Z −38.2 to +3.8 mm.
- **Material:** one material (`gpu_mid`), PBR, ORM packed, single-sided, opaque.
  - Matte black shroud with gunmetal accents.
  - Black fans.
  - Aluminum fins and nickel heat pipes.
- **References:** MSI datasheet and product pages, TechPowerUp, Guru3D and Lowyat reviews.
- **Credits:** all geometry and textures are original and procedural. No third-party assets, logos or trademarks.
