# tool_cable_tester: two-piece RJ45 / RJ11 network cable tester

- **Files:**
  - `tool_cable_tester.glb` (visual only)
  - `tool_cable_tester.blend` (source)
  - `tool_cable_tester_basecolor.png`, `tool_cable_tester_normal.png`, `tool_cable_tester_orm.png` (1024², ORM = occlusion / roughness / metallic)
  - previews
  - `src_scripts/`. Shared helpers: `tools/geo_helpers.py`, `tools/net_helpers.py`, `tools/simple_mats.py`.
- **Scale:** real world, 1 unit = 1 m, glTF +Y up. Size: main unit 110 x 65 x 28 mm, remote 66 x 34 x 24 mm.
- **Features:**
  - Blue housings.
  - Real RJ45 jacks, 16.5 mm deep, for `cable_ethernet`'s plug (latch down).
  - Each status LED is its own piece, so the game can light them in sequence for the wiring test:
  - `_led_main_1` ... `_led_main_8`, `_led_main_g`
  - `_led_remote_1` ... `_g`
  - Red TEST button and slide switch on the main unit.
- **Nodes:** `tool_cable_tester` (root), with these pieces:
  - `_main`
  - `_remote`
  - `_led_main_1..8, g`
  - `_led_remote_1..8, g`
- **Snap empties** (glTF mm, relative to the root):

| Empty | Position | Use |
|---|---|---|
| `snap_port_main` | (-12.0, 14.0, -55.0) | Main RJ45 jack face; local +Y out of the jack, latch down. |
| `snap_port_remote` | (58.5, 12.0, -33.0) | Remote RJ45 jack face. |
| `snap_test_button` | (14.0, 29.5, 39.0) | TEST button. |

- **Tris:** 1,132
- **Collision:** a `tool_cable_tester-col` box is kept in the `.blend` only.
- **Material:** one material (`tool_cable_tester`), PBR, opaque, single-sided.
- **Credits:** all geometry and textures are original and procedural. No brands or logos. Sizes come from manufacturer data (UNI-T UT33, HT-568R and similar).
