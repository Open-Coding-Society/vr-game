# heart: human heart for the Qikr VR heart lesson (textbook style, real size)

A whole human heart with the great vessels, built for walking round, looking inside, labelling and tracing blood flow.

- The outer wall is split along a coronal plane into `heart_shell_front` and `heart_shell_back`. Hiding the front shows a four-chamber cutaway with the septum, all four valves (with chordae tendineae and papillary muscles) and the openings of the great vessels.
- The interior is a deliberate textbook idealisation, like a classroom cutaway model: the four chambers are arranged so the one cut plane shows all of them. The outside keeps the real shape:
  - the right ventricle forms most of the front
  - the left ventricle forms the apex
  - right and left auricles
  - fat-lined AV and interventricular grooves carrying the coronary arteries (red) and cardiac veins (blue)
- It is generic and original: no text, no labels baked in.

## Files
- `heart.glb`: visual only.
- `heart.blend`: source. The hi-res bake sources are in the `hi` collection.
- `heart_basecolor.png`, `heart_normal.png`, `heart_orm.png`: 1024x1024, ORM = R occlusion / G roughness / B metallic (0).
- `heart_preview.png`, `heart_preview_cut.png`, `heart_preview_back.png`.
- `src_scripts/`:
  - `anatomy.py`: signed-distance anatomy in mm.
  - `build_geo.py`: surface nets, then decimation and pieces.
  - `build_valves.py`
  - `build_tex.py`: vertex colouring, then hi-to-low bake, glb export.
  - `preview.py`, `check_render.py`

## Conventions
- **Axes and scale:** glTF +Y up, 1 unit = 1 m, modelled at real size.
  - Base of the ventricles to apex: about 12 cm.
  - Overall with the vessel stubs: 0.119 m wide (X) x 0.141 m tall (Y) x 0.092 m deep (Z).
  - glTF bounds: X -0.058..0.061, Y -0.061..0.080, Z -0.054..0.038.
- **Origin:** the centre of the heart body. The node `heart` is the root.
- **Front view (anatomical position):** look along −Z at the +Z face. The heart's right side (RA, RV, venae cavae) is on the viewer's left.
- **Material:** one material, `heart`: opaque, single-sided. The valve leaflets are thin solid sheets (0.7–0.9 mm), so they read from both sides without double-sided rendering.
- **No rig.** Every piece is its own node, so it can be scaled, tinted or hidden for the heartbeat.

## Nodes
| Node | What |
|---|---|
| `heart_shell_front` | Anterior half of the outer wall: myocardium, epicardial fat, coronary vessels. Hide it to see inside. |
| `heart_shell_back` | Posterior half of the wall, with the cut face showing wall thickness (LV ~11 mm, RV ~4 mm). |
| `right_atrium`, `right_ventricle`, `left_atrium`, `left_ventricle` | Inner lining of each chamber in the back half, as bowls facing the viewer. Right side is blue-toned, left side red-toned; tint them freely. |
| `septum` | Interventricular (9 mm) and interatrial (3 mm) septum, back half. |
| `valve_tricuspid` | Annulus, 3 leaflets, chordae, 3 papillary muscles. |
| `valve_mitral` | Annulus, chordae, 2 papillary muscles. Children `valve_mitral_leaflet_anterior` / `_posterior` have their origin on the hinge (annulus), so a leaky or prolapsing leaflet can be rotated about it. |
| `valve_pulmonary`, `valve_aortic` | 3 semilunar cusps at the root of each artery. |
| `vena_cava` | Superior and inferior vena cava. |
| `pulmonary_artery` | Trunk, plus left and right pulmonary arteries. |
| `pulmonary_veins` | Four veins into the left atrium. |
| `aorta` | Ascending aorta, arch (brachiocephalic, left common carotid, left subclavian stubs), descending stub. |

## Snaps and flow waypoints
All are empties, children of `heart`. Each one's local +Y points out toward the viewer in front view (glTF +Z).

| Empty | Position (glTF, mm) |
|---|---|
| `snap_right_atrium` | (-38.0, 22.0, -21.6) |
| `snap_right_ventricle` | (-14.0, -16.0, -13.7) |
| `snap_left_atrium` | (24.0, 22.0, -22.7) |
| `snap_left_ventricle` | (16.0, -20.0, -20.2) |
| `snap_valve_tricuspid` | (-25.5, 9.7, 10.5) |
| `snap_valve_pulmonary` | (15.2, 32.5, 27.9) |
| `snap_valve_mitral` | (11.8, 5.2, 4.0) |
| `snap_valve_aortic` | (-9.7, 29.7, 14.2) |
| `flow_vena_cava` | (-37.0, 44.0, -7.0) |
| `flow_right_atrium` | (-35.0, 22.0, -3.0) |
| `flow_right_ventricle` | (-14.0, -14.0, 6.0) |
| `flow_pulmonary_artery` | (13.0, 36.0, 15.0) |
| `flow_pulmonary_veins` | (44.0, 31.0, -27.0) |
| `flow_left_atrium` | (14.0, 21.0, -9.0) |
| `flow_left_ventricle` | (13.0, -16.0, -4.0) |
| `flow_aorta` | (-11.0, 36.0, 2.0) |


- **Label anchors** (`snap_*`) sit on the visible surface of each part, as seen with the front shell hidden.
- **Flow waypoints** (`flow_*`) sit at the centre of each space, in blood-flow order:
  - `flow_vena_cava`, `flow_right_atrium`, `flow_right_ventricle`, `flow_pulmonary_artery`
  - `flow_pulmonary_veins`, `flow_left_atrium`, `flow_left_ventricle`, `flow_aorta`

## Budget
- 24,036 tris in total.
  - Shells: front 5.2k, back 5.6k.
  - Valves: 2.9k.
  - Vessels: 6.3k.
- One 1024x1024 texture set, one material.

## Changes
- v2: closed the open pocket at the pulmonary trunk root. Texture fixes: septum and lining colours, darker brick-red cut wall, crisper fat, blue coronary veins, lighter ambient occlusion, cleaned normal map, no seams. Node and empty names are unchanged.
