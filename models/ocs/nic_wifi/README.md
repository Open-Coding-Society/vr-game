# nic_wifi: PCIe x1 Wi-Fi 6E card (the "network card")

- **Files:**
  - `nic_wifi.glb` (visual only)
  - `nic_wifi.blend` (source)
  - `nic_wifi_basecolor.png`, `nic_wifi_normal.png`, `nic_wifi_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/` (`build_geo.py`, `build_mats.py`, `finalize.py`)
- **Use:** parts list "Wi-Fi card / network card (NIC)". The player seats it in a PCIe slot, screws the bracket down, then screws on the two antennas.
- **Reference:** generic AX210-class add-in cards (web image search, Dec 1): a black PCB, a black finned heatsink over the M.2 Wi-Fi module, a white 4-pin Bluetooth USB header, two gold RP-SMA jacks on a full-height bracket, and two black dual-band antennas. No logos.
- **Sizes:**
  - **PCB:** 75 x 64 mm, low-profile height.
  - **x1 edge fingers:** 21.6 mm, with the key notch 1.9 mm wide.
  - **Bracket:** CEM full height, 120.02 x 18.42 mm, with an 11.43 mm flange, an L-tab to the PCB and vent slots.
  - **RP-SMA jacks:** 6.35 mm barrels, 8 mm hex nuts, at 72 and 100 mm above the finger bottom.
  - **Antennas:** about 195 mm long, 10 mm whip.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
- **Origin:** the boards' PCIe snap convention. That is the finger bottom at the slot floor, the x16 finger-span centre, and the PCB mid-plane. The bracket is toward +X; components face glTF −Z, the same side as the GPUs' coolers.
  - The key notch is at +30 mm and the bracket inner face at +89.05 mm, matching the boards' slots.
- **Pieces:** `_pcb`, `_heatsink`, `_components`, `_bracket`, `_jacks` (with pigtails), `_antenna_1`, `_antenna_2`.
  - Each antenna's origin is on its jack axis at the bracket's outer face. The default pose is upright, splayed ±30°.
- **Snap empties** (glTF mm):

| Empty | Position | Use |
|---|---|---|
| `snap_slot` | (0, 0, 0) | Put on a board `snap_pcie_x16_N`, or an x1 slot position below |
| `snap_bracket_screw` | (97.75, 112.02, −6.6) | Bracket screw. Local glTF +Y points down, so the screw is driven along −Y |
| `snap_antenna_1` / `_2` | (89.95, 72 / 100, −6.6) | Antenna seat. Local glTF +Y points out of the bracket (+X) |

- **x1 slot positions** (glTF mm in the board frame, no rotation; the boards have no x1 snaps):
  - `board_starter`: x 16, y 4.6, z = 0.6, −9.4, −18.9, −42.8, −52.3, −62.3, −73.4, −84.0, −94.6, −105.1, −116.3 or −125.7.
  - `board_mid`: (34, 4.6, −133.6).
  - Any x16 slot also works (`snap_pcie_x16_N`).
- **Fit test (Dec 1):** no contact with the slot housings or the board in:
  - `board_starter`: `snap_pcie_x16_1` and the x1 slots at z 0.6 and −125.7.
  - `board_mid`: `snap_pcie_x16_1` and the x1 slot.
  - `board_high`: `snap_pcie_x16_2`.
- **Collision:** `nic_wifi-col` box in the `.blend` only (card and bracket; the antennas are not included).
- **Tris:** 2,356
