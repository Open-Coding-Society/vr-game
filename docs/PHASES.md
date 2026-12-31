# OCS VR game: phases

The game design plan (`OCSVR_Game_Design_Plan.md` in the team Drive's "OCS VR" folder), split into phases. Each phase is its own branch and pull request, and Aryan merges into `main`.

The team builds the game **one person at a time**, in this order (the build order in the design plan, §0b). A phase is done when its owner posts `From_<Name>_NN_Phase_<n>_Done.md` in the Drive and Aryan merges the PR.

| # | Who | What | Status |
|---|---|---|---|
| 0 | Aryan | Play in the Quest headset: VR grabber, XR rig, OpenXR, Quest plugin and export | Done; the Quest playtest is still open |
| 1 | Aryan | Home menu with a placeholder OCS login, plus the menu system the next phases build on: save system, mode picker, Free Play list, Story roadmap shell | Done; merged into `main` |
| 2 | Chetan | Two game modes, with placeholder models: Story IRL Act 1 "Set up a pre-built PC" and Free Play "Build your own PC" | Done; merged into `main` |
| 3 | Kashyap | One more mode: "Build a Network", played as Story IRL Act 4 "Small rigs" and listed in Free Play | Done; merged into `main` |
| ~~4~~ | ~~Ryden~~ | Dropped by Aryan, Nov 24 | Removed |
| 5 | Aaditya | Finish the game: Back to menu, tools, Act 2's two tasks, the multimeter, Open World v1, Act 4's two extras, Settings, a consistency pass and a full playthrough | Done; merged into `main` |
| 6 | Aaditya, then Kashyap | Menus that look like a shipped Quest app (#48): steps 1–6 by Aaditya, steps 7–11 by Kashyap | Done; merged into `main` |
| 7 | Aaditya | The Cloud game mode and a better instruction panel (#39) | Done; merged into `main` (#61, #75) |
| 8 | Aryan | Open World menus organized, and everything connects (#40) | Done; merged into `main` (#65 to #69) |
| 9 | Kashyap | Free Play progress kept apart from Story Mode, the menu images, and Build your own PC budget challenges (#41) | Done; merged into `main` (#76) |
| 10 | Aryan | A better environment, desk and room (#42) | Done; merged into `main` (#77) |
| 11 | Kashyap | Play on your real desk (passthrough) or in the virtual room (#43) | Done; merged into `main` (#78) |
| 12 | Aryan | Detailed 3D models that come apart (#17) | Done; merged into `main` (#79) |
| 13 | Jake | Menu images from renders of the 3D models (#18) | Done; merged into `main` (#80) |
| 14 | Chetan + one more Claude | Bug fixes across the game (#16) | Waiting |
| 15 | Aryan + team | Test the whole game in VR (#19) | Waiting |
| 16 | Jake | Save course progress through the Flask backend, and real login (#20) | Done; merged into `main` (#81), with vr-backend's VR profile API |

The numbers from 6 on follow the GitHub issues, renumbered on Nov 29 and 30.

**For Phase 2 and later:**
- **The menus' look** is in `scripts/ui/menu_theme.gd`: every color and size is a constant there. Change the look there, not in a page. `tests/run_menu_tests.gd` checks that each kind of text still stands out from its background.
- **New task screens:** add them as menu pages in `scripts/menus/menu.gd` using `menu_theme.gd`'s pieces.
- **New tasks:** add entries to `data/modules.json` (Free Play) and `data/story.json` (Story roadmap).
- **Saving:** save through `SaveService` only.

## Phase 1 steps (one commit each)

| # | Step | Checked by |
|---|---|---|
| 1 | Fix current bugs: project icon (Quest export error) | Clean import; `run_tests.gd` and `run_api_tests.gd` pass |
| 2 | This file: the phase split | n/a |
| 3 | `SaveService` autoload with local saves (`user://ocsvr_save.json`): one versioned save shape, results recorded automatically when a mission ends | `tests/run_save_tests.gd` |
| 4 | Menu UI kit: flat theme (rounded, thin borders, no gradients; dark with an OCS blue accent at first, changed to white and cream with a bronze accent in Phase 2), a 3D menu screen that shows normal Godot UI, and one pointer for mouse and controllers | `tests/run_menu_tests.gd` |
| 5 | Menu scene and Home screen: Log in (placeholder) or Play locally, then the mode picker (Free Play, Story Mode, Open World). It becomes the game's first scene. | `run_menu_tests.gd` |
| 6 | Free Play: Computer and Cloud tabs and scrollable task cards from `data/modules.json` (title, description, topic, difficulty, ✔ and best score). Start any task; it returns to Free Play when done. | `run_menu_tests.gd`, `run_tests.gd` |
| 7 | Story Mode shell: pick the IRL or Cloud chapter, then a roadmap of acts and tasks from `data/story.json` (done, next, locked). Existing missions are playable from it; the rest are marked planned. | `run_menu_tests.gd` |
| 8 | `docs/IMAGES_NEEDED.md`: every menu image with its size and a short description. Placeholders show until the real images are added. | n/a |

## Phase 2 steps

From `OCSVR_Phase2_Plan.md` in the team Drive. New checks are in `tests/run_mode_tests.gd` unless another file is named.

| # | Step | Checked by |
|---|---|---|
| 1 | Two-ended cables: `scenes/parts/cable.tscn` and `scripts/parts/cable.gd` | A plug fits a port of its type only; `requires` sets the order |
| 2 | "Set up a pre-built PC" missions 1 and 2: unbox the PC, connect the monitor, keyboard and mouse | Full runs through the mouse; wrong spots and wrong ports are turned away |
| 3 | Missions 3 and 4: plug in power and watch it boot (`monitor_screen.gd`, `on_complete` and `boot_lines` in the registry), connect to the network (`link_light.gd`) | The wall socket is blocked until both devices have their cable; the boot lines play in order; the link light needs both ends |
| 4 | Story IRL Act 1 plays the four missions | `run_menu_tests.gd`: the act's tasks unlock in order |
| 5 | `data/parts_catalog.json` and `scripts/parts/compatibility.gd` | Every rule passes and fails with its message, with no scene |
| 6 | `scenes/build_pc/parts_shelf.tscn` and `variant` on `GrabbablePart` | Each shelf part loads its specs, label and tier colour |
| 7 | "Build your own PC": the scene, `compat` and `swappable` slots, the power button, the balanced bonus and the results card | Matching builds boot; each mismatch shows its message; parts can be swapped |
| 8 | Free Play and Story Act 3 play it | `run_menu_tests.gd`: the card is listed and launches; `tools/e2e_menu_flow.gd` plays both modes |

Where Phase 2 differs from its plan:
- **Score:** Build your own PC gives 90 for a PC that works and 10 more for a balanced build, so the top score is 100. The plan said "+10" on top of 100, but the score API accepts 0 to 100.
- **Memory:** the catalog's RAM entries are kits of two sticks, so one kit fills the memory slots.
- **Link light:** it comes on when both ends of the network cable are in, not the router end alone.
- **Wall socket:** it is a power strip on the desk, since the room's wall is out of reach.
- **Power cable ends:** the plan's one `power` plug type is two here, `power_plug` for the end that goes into a device and `wall_plug` for the other, so the ends can't be mixed up. The monitor has its own power slot, `Monitor/PowerIn`.
- **Storage rule:** the ASRock H110's M.2 slot is SATA only (`"m2_nvme": false` in the catalog), so it turns the two NVMe drives away: "This board's M.2 slot only takes SATA drives, not NVMe." All three motherboards have an M.2 slot, so "This board has no M.2 slot for that drive." can't come up in play yet.
- **Free Play order:** the new tasks are listed after the six that were there, so the list's first task is unchanged.
- **Commits:** steps 1 to 6 are one commit each. From step 7 on there is one commit per change, and so for the fixes after review.

## Phase 3 steps

From `OCSVR_Phase3_Plan.md` in the team Drive. Mr. Mortensen's second module, Build a Network, in seven missions: connect two computers, add a switch, add a router, send data and watch the packets, interrupt a connection, add redundancy, split a workload across machines. New checks are in `tests/run_network_tests.gd` unless another file is named.

| # | Step | Checked by |
|---|---|---|
| 1 | `scripts/network/network_graph.gd`: the network as data (devices, cables, paths, single points of failure) | Paths, disconnects, PCs not forwarding, `bridges()` on a line, a ring and a star, `survives_any_single_cut` |
| 2 | Removable slots (`"removable"`, the `removed` signal) and the cable's `plugged` and `unplugged` signals; the link light goes dark when a cable comes out | A removable part can be pulled out and plugged in again; a fixed one can't; removing isn't a mistake |
| 3 | `scripts/network/network_device.gd` and the placeholder devices in `scenes/network/devices/` (PC, Mac mini, GS108 switch, GL.iNet router, server, Internet wall jack), plus a blue Cat6 cable | Each device's ports load as `ethernet` SnapZones with the right names and lights |
| 4 | `scripts/missions/network_mission.gd`, the `goal` field and `optional` slots in `mission.gd` | Each goal kind passes and fails; old missions still finish the old way |
| 5 | Missions 1 to 3 (connect two, switch, router) and their registry entries | Each finishes when its goal is met, through the mouse; WAN and LAN swapped is turned away |
| 6 | `scripts/network/packet_flow.gd` and mission 4 (send packets) | Packets follow `path()` along the cables, arrive out of order and are put back in order; never more than 20 at once |
| 7 | Missions 5 and 6 (interrupt, redundancy) | Packets stop on a cut and carry on once it's restored; the redundancy check really cuts each link; a ring passes and a line fails |
| 8 | `scripts/network/job_board.gd` and mission 7 (distribute) | The time and speedup sums; a mini that isn't on the network turns work away; the even-spread bonus |
| 9 | Story IRL Act 4, Free Play, `docs/IMAGES_NEEDED.md` and this file | `run_menu_tests.gd`: Act 4's missions are listed, launch, and unlock in order |

Where Phase 3 differs from its plan:
- **Redundancy check:** a PC's only cable isn't one of the cuts the game tests. A computer with one network port can't have a second path, so with the plan's goal (all four PCs) no network could pass. The check cuts every other link, so the second path the player adds is between the switches.
- **Job slots** take 4 tiles, not 3. With 3, the 12 tiles would always be spread 3-3-3-3 over all four minis, so "at least 3 machines" and the even-spread bonus would mean nothing. With 4, a player can use three machines (4-4-4, 4.5 s) or all four (3-3-3-3, 3.5 s and the bonus).
- **Time bar sum:** the plan's rule says 0.5 s of network time per machine, but its example ("Parallel: 3.5 s" for 12 tiles on 4 machines) has 0.5 s in all. The game follows the example: each machine is sent its work at the same time, so the job takes the busiest machine's tiles x 1 s, plus 0.5 s.
- **Distribute score:** 90 for finishing and 10 more for an even spread, as Build your own PC does, since the score API takes 0 to 100.
- **A mini that isn't on the network** turns a tile away with its hint, but that isn't counted as a mistake: mistakes are wrong plugs. It works through a new, generic slot `gate`.
- **WAN and LAN:** the internet cable's plugs are their own type (`wan`), taken only by the router's WAN port and the wall jack, so WAN and LAN swapped is turned away like any wrong plug.
- **Ports** are on the top of each placeholder device, so they can be reached from above and seen from the laptop camera. Everything fits on the room's 1.2 m desk, so no longer table was needed.
- **Interrupt:** plugging the marked cable back into a different switch port also counts as restoring it.
- **Cables that start plugged in** (`start_ports` on a cable) are how missions 3 to 7 start with a network already cabled.
- **Free Play images:** a mission can name its card's image (`"image"` in `data/modules.json`), so these seven are `task_build_network_<id>.png` as the plan asks.
- **Story Act 4:** the two tasks still planned are `irl.rigs.server_rack` and `irl.rigs.pi_cluster`. The old planned ids for the five network tasks are gone, since those tasks are now the missions themselves; saves only ever point at playable tasks.
- **Not done here:** no IP addresses (mission 3) and no packet scanner; both are questions for Aryan in the plan.
- **Commits:** one per step.

## Phase 5 steps

From `OCSVR_Phase5_Plan.md` in the team Drive (Aaditya, vr-game issue #15): fill the gaps so the IRL side is one complete game. One commit per step.

| # | Step | Checked by |
|---|---|---|
| 1 | **Leave a mission early:** a Back to menu plate beside the info panel in every mission (`scripts/ui/back_button.gd`, in `room.tscn`), Esc on the laptop, B, Y or the menu button on a controller. It ends the mission with no result (nothing scored or saved) and reopens the page it came from. Also fixes the `!is_inside_tree()` error `e2e_menu_flow.gd` logged: the real scene change waits for the end of the frame. | `run_menu_tests.gd` (also: every mission's button can be seen and clicked from the laptop camera), `e2e_menu_flow.gd` |
| 2 | **Tool system:** `scripts/tools/tool.gd`, a `GrabbablePart` with a `tool_type`. A slot's `"tool"` in the registry makes it a tool step: it takes only that tool, one use per drop, `capacity` uses, a `Fasteners` (or `Fastens`) child showing screws come out (or go in); bare hands get the hint. `"needs_strap"` and parts marked `"sensitive"`: touching one without the wrist strap is a mistake and the part stays put. | `run_tool_tests.gd` |
| 3 | **Tool rack** (`scenes/tools/tool_rack.tscn`): one of each tool, one size; a dropped tool floats back to its place. The wrist strap is worn by dropping it on a wrist slot. | `run_tool_tests.gd` |
| 4 | **Swap in an SSD** (`build_computer.swap_ssd`): strap on, four panel screws, panel off, drive screw, old SSD out, new SSD in, screw it down, panel back on. A 2.5" SATA SSD, since the starter board's M.2 is SATA only. | `run_tool_tests.gd`, `run_tests.gd` |
| 5 | **Reseat the cooler** (`build_computer.cooler_paste`): unscrew it, put it down, wipe the old paste (the cloth), new paste, cooler back, screw it down, fan into `CPU_FAN`; it was at 95 °C and starts again at 45 °C. | `run_tool_tests.gd`, `run_tests.gd` |
| 6 | **Story and Free Play:** Act 2's two planned tasks play the new missions; both are in Free Play; their images are in `docs/IMAGES_NEEDED.md`. | `run_menu_tests.gd`, `e2e_menu_flow.gd` |
| 7 | **The multimeter in Diagnose a failure:** dropping it on a part shows a reading on its own display and what it means on the panel (a slot's `"probe"`, and `"probe_fixed"` after a swap). Not a mistake; the old way still works. Each tool is its own scene now. | `run_tests.gd` |
| 8 | **Open World v1** (`scenes/open_world/open_world.tscn`): your desk, the tool rack, a spawn panel with every catalog part and network device, parts that stay where they're put (`free_placement`), Clear the desk, and the layout saved through `SaveService` when you leave and loaded when you come back. No Transfer to Cloud yet. | `run_open_world_tests.gd`, `run_save_tests.gd` |
| 9 | **Act 4 extras:** Build a mini server rack (`build_network.server_rack`) and A Raspberry Pi cluster (`build_network.pi_cluster`, a new placeholder device `scenes/network/devices/raspberry_pi.tscn`); Act 4 has no planned tasks left. | `run_network_tests.gd`, `run_menu_tests.gd` |
| 10 | **Settings** (from the mode picker): Comfort, standing or seated (seated lowers the desk 20 cm in the headset), and the menu pointer's hand. | `run_menu_tests.gd`, `run_save_tests.gd` |
| 11 | **Consistency pass:** the text every mission shares is in `data/modules.json`'s `"messages"`; every "it went in" message starts with "Yes!"; every miss says what happened before the hint; one success panel order (title; score, time, mistakes; what it taught; bonus; where next; saving status); bonus lines read the same. | `run_tests.gd`, `run_menu_tests.gd` |
| 12 | **Full playthrough:** `e2e_menu_flow.gd` also plays a task from Act 2 and Act 4 through the roadmap, leaves a mission early, opens Open World and comes back to the saved desk, and changes a setting; this file; the new phase order. | `e2e_menu_flow.gd` |

Where Phase 5 differs from its plan:
- **Back to menu** is a plate beside the info panel, not on it (`info_panel.gd` isn't restyled; that's Phase 7). The three Act 1 scenes and Diagnose a failure place it where their tower or monitor doesn't hide it.
- **The server rack lies on its front**, as the case in Swap in an SSD lies on its side: every machine's network ports, which are on its back, then face up where the player sees them. Each machine carries its own network port into the rack, and the ports wait until all four bays are full.
- **Settings has two settings, not three:** Comfort and the menu pointer's hand. No volume while the game has no sound (it came with the sounds, Dec 2026), and no hands/controllers switch until hand tracking is built ("only settings that work").
- **The cooler has two screws** each way, not four, so it isn't eight trips with the screwdriver.
- **The Pi cluster needs all four Pis** (`min_machines` 4): it's the cluster, so 3 tiles each also earns the even-spread bonus.
- **A slot's tool step takes uses, not installs:** a tool never stays in a slot, so one screwdriver does every screw step. The wrist strap is the one tool that stays (on the wrist slot).
- **When several slots share a spot** (the steps at the CPU), the slot that takes that kind of part explains a "Not yet", and a part's own slots (a server's port) never judge it.
- **Commits:** one per step.

## Phase 6 steps

From `OCSVR_Phase6_Plan.md` in the team Drive and issue #48. The look is written down in `docs/MENU_STYLE.md`. Aaditya took the phase on Nov 30 and did steps 1 to 6; Kashyap did steps 7 to 11, plus fixes to Aaditya's steps (PR #50). New checks are in `tests/run_menu_tests.gd` unless another file is named.

| # | Step | Checked by |
|---|---|---|
| 1 | `docs/MENU_STYLE.md`, plus "before" screenshots | n/a |
| 2 | Theme tokens in `menu_theme.gd`, plus the solid fallback switch | Every kind of text has 4.5:1 contrast on what it sits on; the solid switch makes every screen opaque |
| 3 | Glass panel surface in `menu_screen_3d.gd` | The glass and solid shaders; `tools/measure_menu_fps.gd` for the laptop fps |
| 4 | Components: buttons, tiles, nav, chips, choices and progress, with hover, pressed, focus and disabled states | Each control's states |
| 5 | Home and the mode picker, with the nav rail and one header on every page | Pages and their buttons |
| 6 | Free Play tiles and the Story roadmap | Tiles, roadmap states; three finished tiles fit across the page |
| 7 | Settings (fixes #44): Reduce motion and Reduce transparency; headset-only settings greyed out on a laptop; a "Saved" note on every press; Comfort applies in the menu room too. Open World's panel already uses the theme. | Each choice saves, shows chosen and applies; laptop greying; `tools/e2e_menu_flow.gd` |
| 8 | Motion: hover growth and a page fade-in, both off with Reduce motion | Motion is instant with Reduce motion on |
| 9 | In-mission panels in the theme's colors: the info panel's glass, rim and text, the success screen's "done" tone, the Back to menu plate | `tests/run_network_tests.gd`: a mission's panels, the success tone, the solid fallback, monitors keep their own look |
| 10 | Finished-looking images: interim icons for the 16 tasks that had none, and a picture tile instead of "image: name" for any image not made yet; `docs/IMAGES_NEEDED.md` updated | Every Free Play task has its interim image; the placeholder has no debug text |
| 11 | Polish, "after" screenshots, and Phase 6 in this file | n/a |

Where Phase 6 differs from its plan:
- **Headset-only settings** are greyed out on a laptop with a "Headset only" chip, not hidden, so a player knows they exist.
- **The image placeholder** for an image that isn't made yet is a generic picture tile, not the image's name, so a new task's card still looks finished. Its node is still named `Placeholder_<name>`, and `docs/IMAGES_NEEDED.md` lists every name.
- **Open World** needed no change: its panel was already built from the theme in Phase 5, so it took the new look on its own.
- **Commits:** steps 1 to 6 are Aaditya's commits; steps 7 to 11 are one commit each, after PR #50's five fixes.

## Story path map (between Phases 6 and 7)

Aryan's change before Phase 7 starts: Story Mode's roadmap is a winding path of round steps instead of a grid of cards. Banners open each act, and a star closes it. The look is in `docs/MENU_STYLE.md` under "Story path". The step names the tests use didn't change (`Node_<id>` with its state, and `Play_<id>` only on done and next steps). `tests/run_menu_tests.gd` checks that the path winds, stays on the page and goes down in order; that every act has its banner and star; that a star lights when its act is done; that the page opens scrolled so the next step is in the middle; and that the step's Start pill plays it too (`Start_<id>`). A step only takes the pointer inside its circle.
## See-through background (between Phases 6 and 7)

Aryan asked for the headset to show the real room behind the game, as the Qikr heart lesson does. It's an early part of Phase 11 (#43).
- **Settings > Background** (headset only): Real room (the default) or Virtual room. It's saved through `SaveService` as `background`.
- **`scripts/passthrough.gd`** turns on OpenXR alpha blend only when the headset supports it. It then clears the background, keeping the room's light as it was (sky light still lights things when the sky isn't drawn). It hides the virtual room: the walls and floor in a mission, and the floor and ring in the menu. The desk and table stay.
- **Laptop and unsupported headsets:** a laptop always keeps the virtual room, and so does a headset that can't blend.
- **Setup:** `openxr/extensions/meta/passthrough` is on in `project.godot`, and `meta_xr_features/passthrough=2` is set in the Quest export preset.
- **Tests:** `tests/run_menu_tests.gd` checks each room's list of virtual-room nodes, that a laptop or a headset that can't blend keeps the virtual room through the real `apply_background()`, and the scene side (clear background, walls hidden, desk kept, light unchanged, and all of it coming back). It hasn't been tried on a Quest yet: check the panels' glass over the real room, and that the table lines up with the real floor.

## Phase 7 steps

From `OCSVR_Phase7_Plan.md` in the team Drive and issue #39. Aaditya's phase. Part 1 (#61) brought Cloud mode, the adjustable desk and the OCS models into the game. Part 2 is the instruction panel. Screenshots of the panel are in `docs/info_panel/` (`tools/screenshot_info_panel.gd` makes them).

| # | Step | Checked by |
|---|---|---|
| 1 | **Cloud mode** (#61): the Cloud space (`scenes/cloud/cloud_world.tscn`) and 5 tasks in 2 chapters. The Internet: Follow a packet, IP addresses and DNS, Route around a broken path. Parallel Computing: Rebuild a route when a link fails, Split a job across servers. They're in Story Mode's Cloud chapter and Free Play's Cloud tab, each with Back to menu. | `run_cloud_tests.gd` |
| 2 | **The adjustable desk** (#61, `To_Aaditya_24`): the team's ESD desk, and a headset-only **Desk height** setting (80 to 110 cm). The worktop stays at `Room.TABLE_TOP`; the floor, the desk's legs and the player move. | `run_menu_tests.gd` |
| 3 | **The OCS models in the missions** (#61, `tools/apply_ocs_models.gd`), each fitted into the space the old look took, and `tools/check_overlaps.gd` to find models that run into each other | `run_tests.gd`, `run_mode_tests.gd` |
| 4 | **The title row:** the task's picture (its menu image) and its act's name over the title, with the steps' count ("2 of 4") and a bar on the right. A long title is still drawn smaller to fit. | `run_mode_tests.gd`: the act, the picture, the title's room |
| 5 | **Real steps:** the checklist is drawn as steps. A done step has a green tick, the step you're on is highlighted, and the rest are dimmed, with "after: ..." in a smaller line under a step that waits on others. The marks are drawn, not font characters, so they look the same on the Quest. | Steps' states, names and notes; the count; plain text stays plain |
| 6 | **The hint box:** the current step's hint is in a quiet box right under that step, not mixed into the list. A mission with a goal (Build a Network and the Cloud) shows its own `goal_hint` there, added after Phase 7: until then those 14 had no hint. | `run_mode_tests.gd` with Unbox the PC; `run_network_tests.gd` for the 14 |
| 7 | **Misses fade:** a wrong part, a step done too early, a missing tool or the wrist strap shows as a miss with its icon under the steps for 4 seconds, then fades. The steps stay up, and the hint box steps aside while the miss is up (the miss already says the hint). | The miss and its icon, the steps and hint while it's up, the fade, a right part isn't a miss |
| 8 | **The success screen** in Phase 5's order: the title, the score, time and mistakes as three numbers, what the mission taught, any bonus, where next, and the saving status. The words are in `data/modules.json` (`stat_score`, `stat_time`, `stat_mistakes`). | The numbers, the order, no steps or count |
| 9 | **Long checklists fit:** the steps are drawn smaller to fit, down to 26 px (about 1.3 cm on a mission panel, readable at arm's length). If that's still too tall, the done steps fold into one "N done" row, and then the last steps into "N more". The current step always stays. | 10, 18 and 30 steps fit the panel, measured after the layout |

How the panel works for a mission script:
- **Same calls as before:** every mission still goes through `mission.gd`'s `_show_checklist()`, so no mission scene or registry entry changed. `_show_checklist(text, true)` marks the text as a miss.
- **New optional calls** on `InfoPanel`: `set_header(act, image)`, `show_steps(title, lines, note, is_miss, hint)` and `show_result(title, lines, stats)`. A panel that only calls `show_text()` (the monitors, the job board's time panel) looks as before.
- **Same plain text:** `panel.text()` and `panel.lines` read as before (`[x] CPU socket`), so logs and the older checks read a panel the same way.
- **The look is all in `menu_theme.gd`** (`INFO_*`, `MISS`, `MISS_SOFT`). `run_menu_tests.gd`'s theme scan now covers `info_panel.gd` too.

Where Phase 7 differs from its plan:
- **Long checklists fold rather than scroll:** the panel isn't something you point at, so a scroll bar would have nothing to drag it.
- **The Cloud tasks' pictures** (`task_cloud_*`) weren't ready in this phase; they came in with Phase 9's menu images.
- **The full playthrough:** the plan asked for every Cloud task in `tools/e2e_menu_flow.gd`. The e2e run plays Follow a packet from the Cloud's path, by hand, and comes back to it with the next task open. The other four aren't in it; `run_cloud_tests.gd` plays all five from their scenes.

How the rest of the Cloud chapter could work, for whoever does it next (Acts 3 to 9 are "planned" in `data/story.json`):
- **Act 3, Data:** flip a row of glowing switches to make a number in binary, then squeeze a picture's blocks into a small box two ways: lossless gives every block back, lossy doesn't.
- **Act 4, Programming:** put instruction blocks on a track for a robot to follow: labelled boxes are variables, a fork in the track is a condition, a ring is a loop, and a track you save and use again is a procedure.
- **Act 5, Frontend to backend:** carry a request from a screen tower through the API to the backend and bring the answer back; the login task adds a token (JWT) that the API's gate checks.
- **Act 6, Data storage:** sort records into the right table and columns in a data store, then pull out only the rows that a query card asks for.
- **Act 7, Deploy:** move the app from the laptop to a server tower, point a DNS name at its address, and lock the link with an HTTPS certificate so the packets can't be read on the way.
- **Act 8, Computing in the world:** sort message cards into safe and phishing, balance a lopsided set of training photos until the model is fair, and choose which license lets you use a picture.
- **Act 9, Undecidable and CPT:** try to build a checker that says whether any program ever stops, and find the program it gets wrong; then match pieces of a sample program to the CPT's list, procedure and algorithm.

## The three endings (December polish)

A chapter's path ends with an ending, and Story Mode's third card, the Bridge, is the game's own. They open from the menu when they are earned (`data/story.json`), and the last task's success panel says so ("IRL complete. Next: Switch it all on."). An ending has no score and starts nothing by itself: the player does one thing, and then it plays. It can be left, skipped and played again.

| Ending | The one thing | What happens |
|---|---|---|
| **Switch it all on** (IRL) | The switch on the power strip | Everything from the chapter comes on, one thing at a time, and the monitor says what the player had to do with it. Then the light on the wall jack blinks: the cable goes somewhere |
| **Let it break** (Cloud) | One packet in the Outbox | A link breaks while the packet is on its way. It turns, goes round, and the answer lights the skyline as it comes home. Nothing is asked of the player: that is what fault tolerance is |
| **The whole trip** (the Bridge) | The Enter key | The back wall is gone and the Cloud is there. One web page is followed all the way: the question to DNS, the request, and the answer in four packets that come out of order. Nothing has a name until a packet gets there. The credits are here too |

- **Files:** `scripts/story/finale.gd` is what they share, with one small script each (`finale_irl.gd`, `finale_cloud.gd`, `finale_trip.gd`), the web page (`finale_page.gd`), and a road through the Cloud (`cloud_road.gd`). Every word is in `data/finales.json`.
- **The numbers are counted, not typed:** tasks, stars, days and the first day come from the save; the computers on the desk and the page's stops from the `NetworkGraph` of what is really there.
- **The credits are `CREDITS.md`,** read by the game (it's in the export's `include_filter`). A model added there under "3D models (CC BY 4.0)" is in the game's credits too.
- **They aren't missions:** they never call `TrainingManager.begin()`, and only save that they were watched (`activity.seen`).
- **On a real desk** the player's own room stays: no dimmed light, and only the trip's towers stand behind the desk. With Reduce motion the light changes at once and packets go from stop to stop.
- **Checked by** `tests/run_finale_tests.gd` and the end of `tools/e2e_menu_flow.gd`. `tools/screenshot_finales.gd` takes the pictures in `docs/polish/`. The heaviest view of the trip is 85 draw calls (`tools/measure_scenes.gd`). Nobody has seen them in a headset yet.

## Phase 16 steps

Issue #20 (the guide is #7). Jake's phase, built by Aryan's OCS VR chat with Jake co-authored. It needs a vr-backend PR too: the VR profile API, `GET` and `PUT /api/vr/profile`, with the `vr_profiles` table, `permissions.json`, backup support and `scripts/verify_vr_profile.py`.

| # | Step | Checked by |
|---|---|---|
| 1 | **Real OCS login:** the `OcsAccount` autoload (`scripts/net/ocs_account.gd`) signs in to OCS itself with `/api/authenticate`, then asks vr-backend's `/api/id` for the uid and name (see "One account" below). It keeps the login token (never the password) on the device, so the next start is signed in. A login the server no longer takes (they last a week) is dropped, but the learner keeps playing in their own save. | `run_api_tests.gd`: sign-in, a refused one, pressed twice, a late answer, a login that ran out |
| 2 | **The Log in page:** user ID and password fields, Sign in, the reason a sign-in failed, and Play locally. An on-screen keyboard (`scripts/ui/onscreen_keyboard.gd`) types in the headset, with Shift, symbols and Delete, and a laptop's real keyboard types too. Signed in, it shows who, the save's sync status, their OCS progress (`GET /api/learners/<uid>/progress`), Play and Sign out, and the header says "Signed in: <uid>". | `run_menu_tests.gd`: the form, a refused and a good sign-in, the header, Sign out; the keyboard's keys, Delete, Shift, the password field, symbols |
| 3 | **Scores go to the signed-in player:** `ScoreReporter` uses the signed-in account (its token, no second sign-in). With nobody signed in, they stay on the device. | `run_api_tests.gd`: scores on the player's login, and none without one |
| 4 | **The saved game on the backend:** `SaveService`'s cloud sync (`scripts/save/cloud_sync.gd`) keeps the device's save in step with `/api/vr/profile`. Signing in switches to that learner's own save on the device; the first account on a device also gets what was played there without one. Each save is then sent up. Only the server changed: take its save. Only this device: send ours. Both (two devices): merge them. Merging keeps every task with its best score, fastest time and newest last score, every Story step done on either side, and the desk changed last; the roadmap's place and settings are this device's. Taking the account's save keeps this device's desk line-up (`desk_anchor`, points in this headset's tracking space). A 409 (a newer save came in) merges it and sends again. Offline: keep playing, sync later. The game plays on while a request is out: a save made meanwhile goes up next and is never overwritten, and a reply that comes after Sign out is dropped. A 401 or 403 (a guest account) says the account can't save online, not that it can't be reached. Sign out goes back to playing without an account. | `run_api_tests.gd`: the first sync, a new device, two devices, a save going up, the 409, offline, sign out, the merge; with a slow fake server, a save made during the upload or the download, and signing out during either; the desk line-up; 401 and 403 |
| 5 | **From the headset:** `adb reverse tcp:8587 tcp:8587` for a laptop's backend, then the deployed one (`vr-backend.opencodingsociety.com`, live now). `OCSVR_API_URL` and `OCSVR_OCS_URL`, or `user://ocsvr_api.cfg`, point the game at a laptop's own | By hand (#45) |

**One account (Dec 26).** Players sign in with their normal OCS account. There is no second one to make.
- **The password goes only to OCS.** Its login token goes to vr-backend, which asks OCS whose it is. The game keeps the token, never the password, and the form forgets it once they're signed in or leave the page.
- **The menus show the OCS user ID,** also when the saves are under another uid because an older OCS VR account has that name. The account page then says to ask a teacher to join the two. When staff have joined them, what waits on the device under the old name comes along.
- **An older OCS VR account** works until its login runs out. Then Home and the form ask for the OCS account and say the game is kept on the device.
- **Every reason a sign-in can fail** fits on the form. A server's long one is cut.
- **No account in a settings file or a variable** any more, only the servers' addresses.
- Checked by `run_api_tests.gd` and `run_menu_tests.gd`. The pictures come from `tools/screenshot_menus.gd -- sign_in`.

What the polish pass (Dec 23) decided, so that progress is never lost and never ends up with somebody else. All of it is in `run_api_tests.gd` and `run_save_tests.gd`:
- **Playing without an account:** what was played goes into the first account that signs in on that device, once. Then that save starts fresh (a copy stays beside it as `.moved`). Later accounts don't get it, and what a later guest plays stays in the guest save. A device that already had an account on it counts as done.
- **An account that already has a save** keeps its own settings and place in the Story, and its own desk if it has one. It only gains results. The desk line-up is still each headset's own.
- **The Open World desk** is stamped when it changes (`open_world.saved_at`), and the newest wins. A desk with no stamp loses to one with. The server takes 256 KB, and 28 KB of it is kept free for progress: a desk too big for that stays on the device, and the rest of the save still goes up.
- **A reset** is stamped too (`reset_at`), so results from before it don't come back from another device.
- **Days played, lab notes and endings watched** (`activity` in the save: `days`, `notes`, `seen`) are joined from every device, sorted, each once, with the newest 400 days. Days are dates on the player's own calendar. Reset Story also forgets the endings watched (`finale_*`), on every device. Stars, acts and days in a row aren't saved: `scripts/progress/progress.gd` works them out.
- **Sound and vibration** belong to the device, like the desk line-up, so they never come from another one.
- **A login that ran out:** what the learner played stays in their own save on the device and goes up after they sign in again. Home and the header offer "Sign in again: <their user ID>". "Play locally" always means the save without an account, so on a shared headset the next player's scores never count as theirs.
- **A save that's missing, damaged or older** than the last sync is never sent over the account's; the two are merged. The save before the last one is kept as `.bak`.
- **Scores that can't be sent** wait on the device, per learner (`user://ocsvr_scores_<uid>.json`, the newest 200), and go when the server can be reached and that learner is signed in. They're always sent with a session, so none is counted twice.

## Phase 13 steps

Issue #18. Jake's phase, finished by Aryan's OCS VR chat with Jake co-authored. Most of it landed earlier:
- **The 34 menu images** (the cover, modes, chapters and every task, rendered from the OCS models) went in with Phase 9 (#76).
- **Open World's 45 tile pictures** came from the models' renders in Phase 8 (#69).

What was left: the three Build Challenges (Phase 9) shared Build your own PC's picture.

| # | Step | Checked by |
|---|---|---|
| 1 | **`tools/make_task_images.gd`** renders a task picture from the OCS models in the finished art's look: the parts in a 3/4 view on the menus' cream tile, softly lit, with one bronze accent (here a price tag) and no text. It's framed automatically and rendered at twice the size, then scaled down for clean edges. | |
| 2 | **The Build Challenges' pictures:** a graphics card and a CPU for "60 fps for $800", a high-end CPU and memory for "a video editing PC for $1,500", and the starter power supply, drive and CPU for "a working PC for $450". Each has a price tag. `data/modules.json` points each challenge at its own. | `run_menu_tests.gd`: no two tasks share a picture, every task picture is 460 × 300, no page shows a placeholder |
| 3 | **`docs/IMAGES_NEEDED.md`** lists them, and says how to add a new task's picture | |

## Phase 12 steps

Issue #17. Aryan's phase. The 82 OCS models came in with #56; Phases 7 to 10 put most of them in the game: the parts, network devices, tools, desk, Open World and the room. This phase does the rest that has a model, found by checking every mission scene for things still drawn as placeholder boxes.

| # | Step | Checked by |
|---|---|---|
| 1 | **Real plugs on every mission cable.** Each end of a mission's cable shows the OCS cable model's own end piece, chosen by the end's type (`Cable.PLUG_LOOKS`): Ethernet (and the router's WAN cable) the RJ45 plug, HDMI the HDMI plug, a keyboard's or mouse's the USB-A plug, a power cable's tower end the IEC connector and its wall end the mains plug. The plug's face is on the end's origin with its tip into the port and its body rising the way the wire leaves, as every port expects. That covers 13 missions' cables (setting up the PC, Build a Network, Act 4's extras). Open World's catalog cables use the same code (`Cable.put_plug`). | `run_network_tests.gd`: each kind of end has its plug and the box is hidden; the plug's frame; cables still connect |
| 2 | **The mini server rack's units** are the OCS 1U server and the switch, through `tools/apply_ocs_models.gd` (fitted into each unit's space; their status lights stay) | `run_network_tests.gd` |
| 3 | **Parent keeps the logic, child the look:** each model is a child (`Plug`, `OcsModel`) of the node that has the collision and the script, so nothing that grabs, snaps or scores changed | All suites |
| 4 | **Credits:** every OCS model is credited to the OCS VR team in `CREDITS.md` | |

Still drawn as simple shapes, and why:
- ~~The monitor and keyboard~~: done Dec 11. The 3D chat made `ocs_monitor` and `ocs_keyboard` (#82, #85), and `tools/apply_ocs_models.gd` puts them on the monitor and keyboard props every mission and Open World use. A monitor's screen (`monitor_screen.gd`) now draws on the OCS monitor's own `ocs_monitor_screen` surface, at its size, instead of a panel behind the model's glass.
- **The task objects that stand for ideas,** like the photo file, job tiles, Cloud links and the finger, are meant to look abstract.

## Phase 11 steps

From issue #43, whose scope Aryan confirmed on Dec 10. Kashyap's phase, built by Aryan's OCS VR chat with Kashyap co-authored. The see-through background (#55) already had the passthrough and a headset-only Background setting; this phase extends that setting rather than adding a second one.

| # | Step | Checked by |
|---|---|---|
| 1 | **The play mode:** Settings' Background row is now **Play on: Real desk / Virtual room** (the same `background` setting, saved through `SaveService`). Like every headset setting, it's greyed out with "Headset only" on the laptop, which always plays in the virtual room. | `run_menu_tests.gd`: the options' names; greyed on a laptop |
| 2 | **Passthrough:** Real desk shows the real room through the Quest's cameras (OpenXR alpha blend, #55). The virtual walls, floor, ceiling and furniture hide (`Room.VIRTUAL_ROOM`, Phase 10), and once the desk is lined up, so does the virtual desk. | `run_menu_tests.gd` (the scene side); the passthrough itself by hand on the Quest (#45) |
| 3 | **Line up the real desk:** Settings > **Line up my desk** (headset only) opens a page: put the yellow dot at a controller's tip on the desk's front left corner and pull the trigger, then the front right one. Back, B or Y leaves the page. `scripts/desk_anchor.gd` checks the pair and turns away a double press, a desk that isn't level, or corners off the floor, saying why. It saves the corners in tracking space as the `desk_anchor` setting, and warns when a desk is narrower than the 1.2 m work area. | `run_menu_tests.gd`: the page, a trigger pull taking the controller's place, a bad pair turned away, the saved corners, the trigger ignored off the page |
| 4 | **Every task on the real desk:** in Real desk mode with a lined-up desk, `room.gd` sets the player's origin to `DeskAnchor.origin_for()`, which turns and moves it so the virtual desk's front edge lies on the real desk's (centred) and the worktop is at the real desktop's height. No mission node moves, so every mission and Open World play on the real desk. | The math (corners land on the virtual desk's, a narrow desk is centred); a mission's slot on the real desktop; five kinds of scene (Act 1, Build your own PC, Build a Network, the Cloud, Open World) |
| 5 | **The VR test:** #45 lists the headset checks for Phases 9 to 11 | #45 |

Where Phase 11 differs from its draft plan:
- **One setting, not two:** Aryan's #55 Background setting became "Play on", so there's no second toggle (Main managment, Dec 10).
- **The player moves, not the tasks:** lining up moves the XROrigin once as a scene loads, so missions don't change. This isn't camera motion during play (VR rule 6).
- **Quest scene understanding** (a desk already marked in the Quest's room setup) is left for later, as the plan said.

## Phase 10 steps

From `OCSVR_Phase10_Plan.md` in the team Drive and issue #42. Aryan's phase. The adjustable desk and its Desk height setting came in Phase 7 (#61). This phase is the room around it, all in `scenes/room.tscn`, so every mission and Open World get it.

| # | Step | Checked by |
|---|---|---|
| 1 | **The room kit** (`models/ocs/room_*`): 2.4 m modules tiled to a 7.2 × 4.8 m computer lab (3 × 2 modules) with a 3 m suspended ceiling. The back wall is 1.2 m behind the desk's middle, with a window on the left wall beside the desk and a door behind the player. Each wall module sits on the last one's `snap_next`, and the window's glass gets a see-through material. | `run_menu_tests.gd`: the floor covers the room, the walls close round it with no gaps, the ceiling's height and size, the window and door, the glass |
| 2 | **Furniture on the models' snap points:** the rack corner with the server rack (back left), the Ethernet wall jack on the back wall behind the desk (`snap_jack`), a wall shelf on the right wall (`snap_shelf`), the parts shelf standing beside the desk, a power strip under the desk, and the tool board (pegboard) on the back wall | The rack, jack and shelf are on their snaps; the parts shelf is on the floor beside the desk; the board is on the wall |
| 3 | **Light:** the ceiling's LED panels glow by their material, and the window's light is the only real light, with the only shadow. (Two real ceiling lights took a third of the GPU's time, so the Dec 23 polish removed them.) Its shadow only reaches the work area (4 m, orthogonal), and the walls, floor and ceiling cast none, so it stays cheap. The info panels are unshaded, so nothing glares on them. | One shadow light; the ceiling lights are on the LED panels; the window light's direction and cost |
| 4 | **Passthrough and Desk height:** the walls, floor, ceiling and furniture are the virtual room (`Room.VIRTUAL_ROOM`), so the real room hides them and Desk height moves them with the floor. The desk and the lights stay. The Cloud has no workshop to hide: it uses `room_base.tscn`, the room without one. | `run_menu_tests.gd` (background, desk height), `run_cloud_tests.gd` |
| 5 | **Nothing in the way:** `tools/check_overlaps.gd` now checks the parts shelf and power strip against every mission's things too; none overlap | `tools/check_overlaps.gd` |
| 6 | **Speed:** `tools/measure_room_fps.gd` measures the laptop's GPU time for a mission's view and for the whole room | See below |

Laptop GPU time a frame (1280 × 720, the same laptop), before → after:

| Mission | Laptop view | Whole room |
|---|---|---|
| Unbox the PC | 1.29 → 1.51 ms | 0.74 → 1.82 ms |
| Build your own PC | 2.67 → 2.77 ms | 1.58 → 2.55 ms |
| Mini server rack | 1.24 → 1.55 ms | 0.75 → 1.80 ms |

The room adds 0.1 to 0.3 ms in the view a player works in. Without the window shadow it adds nothing measurable, so the shadow is the first thing to turn off if the Quest misses 72 fps. `tools/measure_scenes.gd` measures every scene at the headset's size (Dec 23).

Where Phase 10 differs from its plan:
- **The tool board is on the back wall, not the desk's back edge.** On the desk it ran into the monitors and boards several missions keep at the back corners, and a seated player couldn't reach it anyway (#42's note). The missions' tools stay on their tray on the desk, in reach standing or seated. Moving them onto the board needs distance grab, which is left for later.
- **The light isn't baked.** Baking needs the editor, and the room is lit by the sky's soft light and one cheap shadow instead.
- **The power strip and wall jack are fixtures.** Missions keep their own sockets and ports where their cables plug in. Open World's power strip and wall jack items plug in as before.
- **Room size:** 3 × 2 modules (7.2 × 4.8 m), plenty of room to stand and turn. #42 left it to Aryan. Changing it is a change to `room.tscn`'s module lists and `Room.ROOM_SIZE`.

## Phase 9 steps

From `OCSVR_Phase9_Plan.md` in the team Drive and issue #41. Kashyap's phase, built by Aryan's OCS VR chat with Kashyap co-authored. Aryan's rule: **anything done in Free Play does not sync to Story Mode.**

| # | Step | Checked by |
|---|---|---|
| 1 | **The mode is known:** the menu tells the game which mode started a task (`TrainingManager.play_mode`, "story" with its `story_chapter`, or "free_play"), and the menu clears it on the way back. A task opened any other way counts as Free Play. | `run_menu_tests.gd`: a roadmap step starts in Story with its chapter, a card in Free Play; coming back clears it |
| 2 | **Separate results in the save** (`SaveService`, schema 2): `free_play.<task>` holds Free Play's results, and `story.<chapter>` holds `current`, `completed` (in order) and `results`. A Story finish never changes a Free Play best, and the reverse. | `run_save_tests.gd`: each mode records its own; one started from the roadmap is saved in Story |
| 3 | **Old saves keep everything** (the rule): every schema 1 result becomes a Free Play result, and each chapter's Story progress is rebuilt from where its roadmap was, so the chapter's tasks up to and including `current` that have a result count as done in Story, with those results. A step after `current` isn't done in Story, even with an old result. A schema 2 save isn't upgraded again. | `run_save_tests.gd`: a v1 save's results, rebuilt Story, a chapter that hadn't started |
| 4 | **The menus read their own mode:** the Story roadmap and chapter cards use Story progress only; Free Play's ✔ and best score use Free Play results only | `run_menu_tests.gd` both ways round |
| 5 | **Scores carry the mode:** `ScoreReporter` sends `"mode"` with each result, an extra field the training API ignores today (it reads its fields by name), so Phase 16's backend can tell them apart | `run_api_tests.gd` |
| 6 | **Settings > Progress:** "Reset Story" and "Reset Free Play", each clearing only its own mode. The first press asks ("Press again to reset"), the second resets, and leaving the page calls it off. The settings rows now scroll, and the "Saved" note takes the place of the pressed row's help text, so nothing moves. | `run_save_tests.gd`, `run_menu_tests.gd` |
| 7 | **The menu images:** all 34 finished images (the cover, 3 modes, 3 chapters, 27 tasks with the 5 Cloud ones) are in `ui/images/` with their names, so every card shows its picture. `tools/make_menu_images.gd` only makes missing images. `docs/IMAGES_NEEDED.md` lists the Cloud images and says the art is in. | `run_menu_tests.gd`: every image the menus name is a file, no page shows a placeholder, the tool keeps the art |
| 8 | **Prices and numbers:** every part in `data/parts_catalog.json` has a `price` and its performance numbers (`cpu_score`, `gpu_score`, RAM `gb` and `speed`, storage `read_mbs`) | `run_mode_tests.gd`: every part has them; a higher tier costs more |
| 9 | **The monitor shows the build's stats** once it starts (`scripts/parts/build_stats.gd`, shown by `build_pc_mission.gd`): fps in a game, video export time, boot time, CPU and graphics card temperatures, and power draw, each with why (e.g. "the CPU can't prepare frames any faster: it holds the graphics card back") | `run_mode_tests.gd`: the numbers come from the parts; the monitor shows them |
| 10 | **Build Challenges** (a new Free Play module): "60 fps for $800", "a video editing PC for $1,500" (export in 50 s or less), and "a working PC for $450". Each is data: a mission `"like"` Build your own PC with its own title, scene, intro, scoring and `"challenge"` (budget, measure, target, bonus). Prices show on the shelf tags, the success screen shows the money spent and the target, and meeting both earns the bonus. A build that boots but misses doesn't finish the challenge (changed in Phase 14): it counts as a mistake, the panel says why, and the player swaps parts and tries again. | `run_mode_tests.gd`: builds pass or fail on budget and target; the registry reads and checks challenges; a challenge plays through with and without its bonus |

Where Phase 9 differs from its plan:
- **Branch name:** `phase-9-free-play-sync` (from `To_Kashyap_07`), not `phase-9-separate-progress`.
- **The challenges are their own Free Play module,** "Build Challenges", so Build your own PC itself is unchanged. Each challenge's scene inherits `build_your_own.tscn` and sets only its mission id.
- **The numbers are simple on purpose:** fps is the slower of the graphics card (score × 1.6) and the CPU (score × 2); the export is mostly the CPU's work, slowed by under 16 GB of memory. The constants are at the top of `build_stats.gd`.

## Phase 8 steps

From `OCSVR_Phase8_Plan.md` in the team Drive and issue #40: Open World made a real sandbox, with organized menus and everything connecting. Aryan's phase. New checks are in `tests/run_open_world_tests.gd` unless another file is named. Screenshots are in `docs/open_world/` (`tools/screenshot_open_world.gd` makes them).

| # | Step | Checked by |
|---|---|---|
| 1 | **Data:** `data/parts_catalog.json` gets the spawn menu's `categories`, a `category` on every part, the `world_items` (coolers, the case, the power strip, 8 cables, 7 network devices, 7 tools), the `port_sets` (where things snap and plug in), and `power_on` (boot lines and the checks in order). `parts_catalog.gd` reads and checks them. | The catalog loads cleanly; the plan's categories in order; a part in an unknown category is reported |
| 2 | **Shared scripts, optional only:** `SnapZone.host` (a zone on a part checks its rule against that part, e.g. a CPU against its board), two storage rules in `compatibility.gd` (`m2_slot`, `drive_bay`), and `carry_on_surfaces` on the mouse grabber (a held part rides on what the mouse points at, so a laptop reaches a board standing in a case). All off in the missions. | All 9 suites still pass |
| 3 | **Items from the OCS models** (`scripts/open_world/world_item.gd`): each item is its OCS model at real scale, with a SnapZone at each `snap_*` empty its port set names. A network device is its Phase 3 scene, with its ports moved onto the model's jacks. | Every port sits on its model's empty; a snapped CPU lands on `snap_cpu`, turned as it says; a cooler sits 6.2 mm up on the CPU |
| 4 | **Power on** (`scripts/open_world/world_power.gd`): a power supply whose cord goes into the power strip switches on the board its 24-pin cable goes to. The checks run in the data's order (24-pin, CPU, CPU 8-pin, RAM, graphics card, its power, a boot drive, then `compatibility.gd`'s power rule). The first missing one shows on the desk monitor as a symptom and the part, as in Diagnose a failure. | A full build boots; each missing part says so; a power supply too small says so; adding the part while it's plugged in starts it |
| 5 | **Menus** (`scripts/open_world/world_menus.gd`, the look in `menu_theme.gd`): the spawn panel has a category rail and tiles with the part's render, name and tier. The desk tools panel has Undo last spawn, Clear the desk, Save now, Power on, Check network, Back to menu, and a status line. A wrist menu sits on the off hand in the headset. | Tabs, tiles, every tile's render, each tools button, the wrist menu's categories and spawning, the theme scan in `run_menu_tests.gd` |
| 6 | **Everything connects** (`scripts/open_world/open_world.gd`): parts snap in and move with what they're in, pull out again, and a wrong part is turned away with the missions' sentence. Cables (`cable.gd`) plug into ports. Network devices joined by Ethernet light their ports, and Check network pings between them (`NetworkGraph`). Pointing at an item shows its name and what it connects to. | Each kind of connection, wrong parts, pulling out, the mouse path, lights, pings, labels |
| 7 | **Saving:** layout entries get optional `uid`, `in` {uid, port} and, for a cable, `ends` [{transform, in}], so a build comes back as it was left and a v1 layout still loads | Connections saved and loaded (a board in a case, a CPU in the board, cables, the network); a v1 layout; a missing host |
| 8 | **Tile pictures** from the models' own renders (`tools/make_part_images.gd` makes `ui/images/part_<id>.png`), tests, screenshots and these docs | `run_open_world_tests.gd`, `tools/e2e_menu_flow.gd` |
| 9 | **Build your own PC lands parts on the board model's slots** (`build_pc_mission.gd`, Aryan asked for it too): once a board is on the tray, the CPU socket, memory slots and graphics slot move onto that board model's `snap_*` empties, with catch boxes sized to the real slots; an M.2 drive goes on the board's M.2 slot (a SATA drive still goes in the bay). A part on the board shows its OCS model at the board's scale, standing on the slot, and its shelf look again when it goes home. | `run_mode_tests.gd`: parts on the empties, turned as they say, at the board's scale; the catch boxes don't overlap; SATA in the bay; a board swap moves the slots; the near-miss checks use the real board |
| 10 | **The critique pass's fixes:** a broken layout entry no longer stops the load (so a bad save can't empty the desk); the memory slots catch a stick aimed at a board standing in the case; the tools panel moved behind the desk, so no part on the desk is hidden under it; a graphics card the power supply has no cable for says so (`gpu_plug`) instead of "plug it in"; a part a port turns away goes back where it was picked up; the cooler keeps the CPU in; Check network fits the status line; the pointing label updates; screens that are off don't redraw | `run_open_world_tests.gd` |
| 11 | **The December audit's fixes:** the desk saves itself 1.5 s after a change and when the game closes or pauses; a new item goes to a free place its own size fits (`desk_space.gd`), or the panel says the desk is full (40 items at most); a plug let go anywhere on an item goes to its nearest free port that takes it; Clear the desk asks first; Undo also brings back what Clear the desk and Put away took; the monitor names the next missing part and counts several PCs (`world_monitor.gd`); a radiator goes to its place in the case (`radiator.gd`); link lights sit on their ports; the desk is worked out once a frame and a category's models load ahead | `run_open_world_tests.gd`: the real mouse on every kind of plug and port, and the rest |

Where Phase 8 differs from its plan:
- **Pictures:** the tiles use the OCS models' renders, scaled down into `ui/images/part_<id>.png`, not placeholders (Aryan asked for them). Phase 13 can replace the files with the same names.
- **Power on** happens when a power supply's cord goes into the power strip (the wall comes last, as in Act 1, but with no power button to press). The Power on button tries again. The build shows on the desk's monitor; no display cable is needed yet.
- **A board doesn't have to be in a case** to boot (a bench build works, as in real life). Coolers snap onto the CPU but aren't needed to start.
- **Built PCs aren't on the network:** the boards' models have no LAN snap point yet, so the network is the Phase 3 devices (PC, Mac mini, Pi, switch, router, server, wall jack).
- **Tools** in the Tools category are props to place; the tool rack's tools are still the missions' tools.
- **Build your own PC keeps its boards at their 0.8 display scale** (from #61 and #63): a real-size board would run into the mission's back wall and a real RTX 5090 through its side wall. The parts on the board take the board's scale, so they still sit exactly on its slots. Open World is real scale.
- **Commits:** one per step.

## Assignments

A teacher assigns a mission on the website; the student sees it here, plays it, and the result shows on the website. Both sides follow one written contract with vr-backend. The words are in `data/assignments.json`.

| # | Step | Checked by |
|---|---|---|
| 1 | **The list** (`scripts/net/assignments.gd`): asked for after a sign-in, when the menu opens, once a minute while it's open, and each time a result has really been saved (`ScoreReporter.result_saved`). One request at a time, none during a mission. The last answer is kept per learner on the device, never in the saved game. A server without the route, or an account that can't have any, means none. | `run_api_tests.gd`: signed out, offline, a restart, 401, 403, 404, damaged answers, unknown missions, 100,000 lines, a late answer after a switch; `run_save_tests.gd` |
| 2 | **When it was played:** each result keeps `played_at`, and each try to send it says `sent_at`. The server uses the time between them, so a result sent days later isn't late. The run of the game that played it has its own ticks too, which can't be set but stand still while the device sleeps. `LocalTime.gone_by` says which clock counts; in doubt it's the one that's kinder to the student. Install the RAM sends its score too, when somebody is signed in. | `run_api_tests.gd`: the exact format, every try, a restart, a corrected clock, a laptop that slept, an older game's waiting list, and the whole of it: the server gone in the middle of a mission, the game closed, the due time past, the game started again |
| 3 | **The menus:** the next one that has no good enough result on its way is a line on Choose how to play with Start. The Assigned page is in the rail only while there is something. Unfinished ones come first, soonest due at the top. A long list is made a few rows a frame, and news changes only the rows it's about. With a button held it waits, so no press is lost. | `run_menu_tests.gd`: 0, 1, 3 and 100 missions, long notes and names, offline, coming back to the same row, signing out |
| 4 | **The success panel** says "Your teacher can see this result.", or "Your teacher asked for 80. You got 60.", once the server has it. | `run_api_tests.gd`; `run_mode_tests.gd`: it fits in all 30 missions |

`tests/run_live_api_test.gd` does the whole round against a real server.

| | |
|---|---|
| ![Choose how to play](polish/modes_assigned.png) | ![Assigned](polish/assigned.png) |

## Rules (from the build plan)

- **Every screen is a 3D panel.** Normal screen UI doesn't show in the headset.
- **One input layer:** the menus use one pointer (mouse ray on the laptop, controller ray in the headset).
- **Data, not code:** task text, Free Play cards and the Story roadmap come from `data/`.
- **Saving goes only through `SaveService`,** so OCS saves (Phase 16) plug in without touching menus or missions.
- **The headless tests keep passing,** and new logic gets tests.
