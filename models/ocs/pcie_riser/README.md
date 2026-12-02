# pcie_riser: USB 3.0 PCIe x1-to-x16 riser kit (the classroom rig's risers)

- **Files:**
  - `pcie_riser.glb` (visual only)
  - `pcie_riser.blend` (source)
  - `pcie_riser_basecolor.png`, `pcie_riser_normal.png`, `pcie_riser_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. Shared: `tools/geo_helpers.py`, `tools/simple_mats.py`.
- **References:**
  - Classroom photo rig_antec_hcp1300_dvi_risers.jpg, which shows red x16 risers under the GPUs.
  - The 009S kit spec: 130 x 44 mm board, 60 cm blue USB 3.0 cable.
  - The model is generic, with no text or logos.
- **Kit parts:**
  - This model: the riser board and the x1 adapter card.
  - `cable_usb3`: the USB cable between them.
  - `cable_pcie` (6-pin) or `cable_sata_power`: board power.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up.
- **Origin:** the centre of the bottom of the board's standoffs. Put it straight on `rig_frame`'s `snap_gpu_rail_N`, with no offset or rotation.
- **Facing:** the card's bracket side, and the front of the rig, is glTF +Z.
- **Pieces:**
  - `pcie_riser_board`: black PCB 130 x 44 x 1.6 mm, four 6 mm brass standoffs, screw heads, and solder rows beside the slot.
  - `pcie_riser_slot`: red x16 slot, 89 mm housing. The card floor is 9.0 mm above the origin, which is the height `rig_frame` and `gpu_starter` were fitted to. The slot is 10.85 mm tall instead of the spec 11.25 mm, so `gpu_starter`'s VRM capacitors clear it. Its retention latch is at the back end.
  - `pcie_riser_usb_board`: USB-A receptacle 16 mm behind the front edge. It exits sideways (+X, under the GPU cooler), because an end-facing port would hit the GPU bracket.
  - `pcie_riser_power`: on the −X side, a PCIe 6-pin header (2x3 Mini-Fit, latch on −X) and a SATA 15-pin. On the +X side, a Molex 4-pin (cream nylon, opening toward the back). Also two capacitors and a green LED.
  - `pcie_riser_adapter`: the x1 card. Its fingers span 21.2 mm (PCIe CEM x1), with separate gold pads and the key notch 11.65 mm from the −X end.
  - `pcie_riser_usb_adapter`: the vertical USB-A receptacle on top of the x1 card.
- **Snap empties** (glTF mm, relative to the root):

| Empty | Position | Use |
|---|---|---|
| `snap_card` | (0, 9.0, 0), rotated −90° about Y | Put `gpu_starter`'s origin here. The card's frame then has its bracket toward +Z (front) and its cooler toward +X. |
| `snap_usb_board` | (23.0, 10.45, 51.0) | Board USB receptacle face. Local +Z points out (+X), local +Y up. Put `cable_usb3`'s `snap_end_a` or `snap_end_b` here. |
| `snap_usb_adapter` | (64.0, 41.0, −3.65) | Adapter USB receptacle face, pointing up. It has the same frame and takes the other cable end. |
| `snap_power_6pin` | (−15.5, 20.6, −51.0) | Top of the 6-pin header, local +Y (glTF) out. The `cable_pcie` plug goes in along −Y. |
| `snap_power_sata` | (−18.5, 13.6, −31.0) | SATA power header top, local +Y out. |
| `snap_power_molex` | (9.0, 11.6, −57.0) | Molex face, local +Y toward the back (−Z). |
| `snap_adapter_slot` | (62.0, 0, 0) | Bottom centre of the adapter's fingers. Put it on the motherboard's x1 slot snap, fingers down. |

- **Fit test (Dec 1):** `gpu_starter` was seated on `snap_card` and `cable_usb3` was plugged into `snap_usb_board`. There is no geometry overlap apart from the card fingers resting on the slot floor.
- **Tris:** 1,648
- **Collision:** a `pcie_riser-col` box is kept in the `.blend` only.
