# OCS VR: the Godot project

Immersive training for **AP CSP Unit 4** (Computer Systems and Networks), built in **Godot 4.7.2** for the **Meta Quest**: students build a computer, then a network, and each level's score is saved to the team's Flask backend ([Open-Coding-Society/vr-backend](https://github.com/Open-Coding-Society/vr-backend)).

The work follows the team build plan (`OCSVR_Training_Plan.md` section 5 in the team Drive): laptop first, then the Quest.

## Open it

Anybody can: the repo is public, so there is nobody to ask for access. [SETUP.md](SETUP.md) has every step for a Mac and for Windows. In short:

1. Install **Godot 4.7.2**, the standard version (not .NET).
2. Clone the game into your `opencs` folder:

   ```bash
   mkdir -p ~/opencs && cd ~/opencs
   git clone https://github.com/Open-Coding-Society/vr-game.git
   ```

   On Windows, do this on the Windows side, not inside Ubuntu (WSL): SETUP.md shows how.
3. Open Godot. In the Project Manager click **Import**, choose `opencs/vr-game/project.godot`, and click **Import** again. The first time takes about 5 to 15 minutes, once, while Godot gets every 3D model ready (4 minutes on a fast laptop). After that it opens in seconds.
4. Click the **▶ Run Project** button at the top right (or press F5, on a Mac ⌘B).

No headset is needed: it plays with the mouse.

## Play it

Sign in with your OCS account, or choose **Play locally**. The next page says what each way to play is for:

| | What it's for |
|---|---|
| **Story Mode** | Learn step by step: every level, in order. **Start here:** IRL, Act 1 |
| **Free Play** | Pick any level to practice, in any order |
| **Open World** | Build anything you like. No levels, no score |
| **Troubleshoot** | Find and fix one secret fault against the clock |

A **level** is one thing to do at the desk, like unboxing a PC or putting in memory. When you finish one, the game shows your score and what it taught, then goes back to the menu, or at once with **Back to menu**. A **lesson** is a page on the OCS website, and some lessons have a few of these levels. When you're signed in and OCS has your result, the game says "Result saved. Go back to your lesson on OCS."

In the code a level is still called a `mission` (`mission.gd`, `mission_id`, `scripts/missions/`). Those names are in saved games and on the server, so they stay.

To play one level on its own, open its scene and click **Run Current Scene**, the button with the film clapper near ▶ (F6, on a Mac ⌘R).

## Status

| Build-plan step | State |
|---|---|
| 1. Laptop workbench + one snap task | **Done:** drag the RAM stick into the RAM slot with the mouse |
| 2. One full level ("Identify components") with hints and a success panel | **Done:** CPU, RAM, SSD and keyboard into their places, checklist and hints on a 3D panel, score/time/attempts on success |
| 4. `TrainingManager` autoload + module registry | **Done:** levels are data in `data/modules.json`; one generic level script |
| The levels | **Done:** 30 in six modules: Build a Computer (9), Set up a pre-built PC (4), Build a Network (9), Build Challenges (3), The Internet (3) and Parallel Computing (2). All of them can be played on a laptop |
| 5. Send scores to Flask | **Done:** each finished level is saved through the training API (sign in, start a session, complete it with retries) |
| OpenXR, Quest export preset, vendors plugin | **Done:** all three are in this repo. The team's playtest on the Quest is still to do |

## How it fits together

| File | Job |
|---|---|
| `scenes/room.tscn` | The room every level uses: light, floor, table, standing camera, grab layer (`scripts/room.gd`) |
| `scenes/build_computer/identify_components.tscn` | Module 1, level 1: a motherboard with CPU socket, RAM slot and M.2 slot, a USB spot for the keyboard, the four parts, and the info panel |
| `data/modules.json` | **The module registry**: every module and level, with its scene, intro and success text, scoring, and each part's and slot's type, name and hint |
| `scripts/module_registry.gd` | Reads and checks the registry; a typo is reported with the field that's wrong |
| `scripts/training_manager.gd` | **The `TrainingManager` autoload**: Intro → Active (first grab starts the clock) → Success; mistakes, score, attempts; emits `module_completed(module_id, score, duration_s)` |
| `scripts/net/score_reporter.gd` | **The `ScoreReporter` autoload**: on `mission_started` it starts a server session; on `module_completed` it completes it with score, time, attempts and device, retrying if the server can't be reached. A result that can't be sent waits on the device, with when it was played, and goes later |
| `scripts/net/assignments.gd` | What a teacher assigned to whoever is signed in (a child of `OcsAccount`): asks the backend, keeps the last answer on the device, and puts due dates and statuses into words (`data/assignments.json`) |
| `scripts/net/training_api.gd` | The HTTP client for two servers. OCS itself (`ocs_url`) for signing in, `POST /api/authenticate`, so an OCS password goes nowhere else, and for the results of an OCS lesson, `POST /api/activities/sessions` and `.../<session_id>/complete`. The backend (`base_url`) for the rest: `/api/id`, `/api/sessions/start`, `/api/sessions/complete`, `/api/learners/<uid>/progress`, `/api/vr/profile` and `/api/vr/assignments`, with the login token as `Authorization: OCS <token>` |
| `scripts/missions/mission.gd` | The script every level scene uses (Build your own PC extends it): gives the scene's parts and slots their registry data and drives the panel |
| `scripts/ui/info_panel.gd` | The in-level instruction panel (SubViewport on a quad): a title row with the task's picture, act and step count; the checklist as steps with a hint box; misses that fade; the success screen |
| `scripts/missions/stuck_hints.gd` | The "I'm stuck" hints: builds them from the step the player is on (no online AI), with the short templates and the "why" sentences in `data/hints.json`. See "I'm stuck" below |
| `scripts/ui/hint_button.gd`, `scripts/ui/hint_pulse.gd` | The "I'm stuck" button beside every level's panel, and the short glow round a part and its slot |
| `scenes/build_computer/assemble_system.tscn` | Module 1, level 3: mount the motherboard, PSU and SSD in a case, power last |
| `scenes/build_computer/execute_task.tscn` | Module 1, level 4: carry a photo file from the SSD to RAM, the CPU, then the screen |
| `scenes/build_computer/add_capacity.tscn` | Module 1, level 5 (advanced): install a GPU, then send step-by-step jobs to the CPU and parallel jobs to the GPU |
| `scenes/build_computer/diagnose_failure.tscn` | Module 1, level 6 (advanced): read the symptoms, find the broken RAM, then the dead SSD, and swap in spares |
| `scenes/setup_pc/` | Module 2, "Set up a pre-built PC" (Story IRL Act 1): `unbox`, `connect_peripherals`, `power_on` and `go_online`, plus the props in `props/`, which show the OCS models |
| `scenes/build_pc/build_your_own.tscn` | "Build your own PC": pick a motherboard, CPU, memory, storage, graphics card and power supply from three tiers; it only boots if they work together |
| `scenes/build_pc/parts_shelf.tscn` | The shelf of parts for it: five kinds in three tiers |
| `scenes/parts/cable.tscn` | A cable: a grabbable plug at each end and a wire between them (`scripts/parts/cable.gd`) |
| `scenes/workbench.tscn` | The "Install the RAM" practice level (step 1's workbench, now registry-only) |
| `scripts/grabbable_part.gd` | A part you can pick up. Knows its `part_type`; on a drop it picks the one slot that judges it (so a keyboard over three slots is one mistake, not three); goes home if not installed. With a `variant`, it takes its type, name and colour from the parts catalog |
| `scripts/snap_zone.gd` | A slot (`Area3D`) with a `hint`. It judges a dropped part: right type → installs it and emits `snapped`; wrong type → emits `rejected`. Options from the registry add order, capacity, swapping and compatibility rules |
| `scripts/input/mouse_grabber.gd` | The laptop's grab/drop layer: press, carry, release. The only script that knows about the mouse |
| `data/parts_catalog.json` | The three tiers of each PC part and their specs, read by `scripts/parts/parts_catalog.gd` |
| `scripts/parts/compatibility.gd` | Whether parts work together: one pure function per rule, each returning the message a student reads when it fails |
| `scripts/parts/monitor_screen.gd` | A monitor's picture: plays a level's boot lines, shows the desktop or a message |
| `scripts/parts/fan_spin.gd`, `part_lights.gd` | A PC that comes on: its fans turn and its LEDs light. Only pieces that are a mesh of their own can (`KEEP` in `tools/model_import.gd`) |
| `scripts/parts/link_light.gd` | A status light that comes on when the slots it watches are filled |
| `scripts/missions/build_pc_mission.gd` | What only Build your own PC does, on top of `mission.gd`: the reason on the monitor, the balanced bonus, the build on the results card |
| `scripts/story/finale.gd` | The three endings of Story Mode: what they share. `finale_irl.gd`, `finale_cloud.gd` and `finale_trip.gd` are one each, their words are in `data/finales.json`, their scenes in `scenes/story/` |
| `tests/run_tests.gd` | Headless checks (below) |
| `tests/run_mode_tests.gd` | Headless checks for the cables, Set up a pre-built PC and Build your own PC |
| `scripts/audio/sfx.gd` | **The `Sfx` autoload**: the sound effects (each kind of part going in, pulling out, a mistake, a task or an act finished, menu clicks, the PC booting and its fans, packets as notes), made in code at start-up, so there are no audio files. It listens to signals the game already has, so levels need no sound code: a new kind of part needs a line in `PART_SOUNDS`. Only what the player does is heard. Settings' "Sound volume" slider (`scripts/ui/volume_row.gd`) sets its bus. `docs/polish/sounds.png` shows them all, and `tools/export_sounds.gd` writes them as `.wav` files to listen to |
| `scripts/input/vibration.gd` | What the controllers let the hands feel: a slot, a part going in, a mistake, a menu button. Settings' "Vibration" turns it off |
| `scripts/tools/tool.gd` | A tool (screwdriver, wrist strap, thermal paste, multimeter, cloth): a part you use, not install. A slot with `"tool"` in the registry is a tool step |
| `scenes/tools/` | One scene per tool, and the tool rack that holds one of each |
| `scripts/troubleshoot/` | **Troubleshooting mode** (master issue #51): `troubleshoot_round.gd` picks one secret fault from a seed and runs the clock and speed bonus; `troubleshoot_pc_mission.gd` (Fix the PC: loose RAM, dead PSU, PC or monitor power unplugged, HDMI unplugged) and `troubleshoot_network_mission.gd` (Fix the network: an unplugged or broken cable) break a working setup and check the fix. The faults' text is the `"troubleshoot"` field in `data/modules.json` |
| `scenes/troubleshoot/` | The two rounds' scenes: Build your own PC's desk with the PC built and cabled, and Interrupt a connection's network with a spare cable and a ping card |
| `scripts/open_world/open_world.gd` | Open World: the spawn panel, parts that stay where they're put, and the desk saved through `SaveService` |
| `tools/make_phase5_scenes.gd` | Writes Phase 5's placeholder scenes (the tools, the rack, Swap in an SSD, Reseat the cooler, Open World, the server rack) from code |

The VR rules from the build plan, and where they show up:

1. **Real scale, 1 unit = 1 m.** The RAM stick is 0.133 m long; the table top is 0.9 m high.
2. **Standing player.** The laptop's camera is at 1.6 m eye height. In the headset it's the player's own height, and Settings has Comfort (standing or seated) and Desk height.
3. **3D, not 2D.** Every part is a 3D object.
4. **UI on 3D panels.** The level panel is a SubViewport drawn on a quad, tilted toward the player; part names are `Label3D`s. No `CanvasLayer` UI, since it doesn't show in the headset.
5. **One input layer.** Parts and SnapZones only see `grab()` and `drop()`. A controller or hand grabber replaces `MouseGrabber` without touching the game.
6. **No camera moving on its own.** The camera is placed once.
7. **Model setup.** Each part is a body with logic and a simple collision shape, with its model as a child named `Mesh`. Most models are the team's own, in `models/ocs/` and `models/cloud/`. A few older ones are in `models/<part>/`: `tools/fit_models.gd` scales each to real size and writes `models/<part>/<part>_visual.tscn`, which the scenes use. Those are CC BY 4.0, so **anyone who adds or swaps a model updates [CREDITS.md](CREDITS.md)**.
8. **Origin at the snap point.** The RAM stick's origin is its bottom edge, and each SnapZone has a `SnapPoint` marker.

## "I'm stuck"

Every level has an **I'm stuck** button just right of its instruction panel (master issue: AI tutor hints, as in the Qikr lesson). Each press shows a hint in the panel's hint box, more specific each time, and a new step starts again at the first:

1. **Next:** what to do, in plain words ("Put the RAM stick in the RAM slot.")
2. **Where:** the part and the slot by name and where they are; they glow for a moment
3. **Why:** one sentence on the CSP idea ("RAM holds what the CPU is working on right now...")

No online AI: the hints come from what the level already knows. A slot level uses the first slot still to fill, the part for it, and, in Build your own PC, the compatibility rule's own words for parts that don't fit. A Build Challenge's PC that would start but is too dear or too slow gets the kind of swap that helps (`scripts/parts/build_advice.gd`), never the power button. Network and Cloud levels use their goal: which device isn't cabled, the cable with a loose end or in the wrong place, where the second path goes, which machine gets the next job. The words are templates in `data/hints.json`, with one "why" sentence per part type and per kind of goal.

Press it with the mouse or **H** on a laptop; in the headset, point at it and pull the trigger, touch it and pull the trigger, or press **A** or **X**. Each press is counted: the save keeps the total for each task (`hints`, added up like `attempts`), and the score report sends it as an extra field the training API ignores today. Hints never cost points.

In a Troubleshooting round the hints never say what's broken, and nothing glows: they say how to test, what the symptom points at, and why testing one thing at a time works. Each fault's `clue` in `data/modules.json` is its second hint.

## Sign in and save to the backend

The game talks to the team's Flask backend ([Open-Coding-Society/vr-backend](https://github.com/Open-Coding-Society/vr-backend)). **Players sign in from the menu** (Home > Sign in with your OCS account) with their OCS account: the same user ID and password as on the OCS website, typed on the panel's keyboard in the headset or the real one on a laptop. Somebody without one makes it at `pages.opencodingsociety.com/signup`, or plays without signing in.
- **The password** goes to OCS (`https://flask.opencodingsociety.com`) and nowhere else, and isn't kept. OCS answers with a login token. The game sends that to the backend, which asks OCS whose it is (`GET /api/id`).
- **Whose game it is:** saves and scores are kept under the user ID the backend gives. It's nearly always the OCS one. When an older OCS VR account already has that name it's another, and the account page says to ask a teacher to join the two.
- **Scores:** every finished level goes to their progress (`POST /api/sessions/...`). It shows in `GET /api/learners/<uid>/progress`, on the Sign in page and on the [OCS VR website](https://github.com/Open-Coding-Society/vr-game-frontend)'s `/capstone/ocsvr/progress/` page.
- **For a lesson on OCS:** a level with a `lesson_id` in `data/modules.json` is part of that lesson, so its result also goes to OCS itself (`POST /api/activities/sessions`, then `.../<session_id>/complete`), on the same login. It waits on the same list, by the same rules. The panel then says "Result saved. Go back to your lesson on OCS." While OCS isn't answering, it waits, the panel says that the lesson gets it later, and it goes by itself. An OCS that doesn't take results yet (404) is nothing the player is told about.
- **The saved game** (Story and Free Play progress, settings, the Open World desk) is kept in step with their account (`GET` and `PUT /api/vr/profile`), so it follows them to any headset or laptop. The desk line-up (Real desk mode) stays on the headset it was made on.
  - The game still reads and writes the save on the device, so it plays the same offline and syncs on the next save.
  - Saves from two devices are merged, keeping the best of each.
- **Assigned levels** (`GET /api/vr/assignments`): what a teacher gave them on the website is on Choose how to play and on the Assigned page, with when it's due and how it's going. The score goes the usual way; the server works out the status.
- **Staying signed in:** the login token (never the password) is kept on the device until Sign out. OCS logins last a week, then the game asks them to sign in again. An account made for OCS VR alone, from before, works until its login runs out. After that the game asks for the OCS account, and what was played stays on the device.

Which servers: the defaults are the live ones, OCS and `https://vr-backend.opencodingsociety.com`, so a headset needs no setup. To test on a laptop, run the backend there with a stand-in for OCS ([SETUP.md](SETUP.md), part B) and give the game both addresses:

```bash
OCSVR_API_URL=http://127.0.0.1:8587 OCSVR_OCS_URL=http://127.0.0.1:8597 godot --path .
```

or put them in a file that stays on your computer, `user://ocsvr_api.cfg` (on a Mac, `~/Library/Application Support/Godot/app_userdata/OCSVR/ocsvr_api.cfg`):

```ini
[api]
base_url="http://127.0.0.1:8587"
ocs_url="http://127.0.0.1:8597"
```

Then sign in from the menu. No user ID or password goes in a setting. A password only ever goes to OCS and a login only to vr-backend, or to a server on the computer the game runs on. Any other address in the settings is refused.

With nobody signed in, the game still plays and keeps the scores on this device, and the success panel says so. On the Quest, `adb reverse tcp:8587 tcp:8587` and `adb reverse tcp:8597 tcp:8597` make the headset's `127.0.0.1` reach the laptop's two servers. Use `127.0.0.1`, not `localhost`: on Windows, Godot can't reach a backend running in WSL through `localhost`.

## Add a level

1. Make a scene: instance `scenes/room.tscn`, add `InfoPanel` (`scripts/ui/info_panel.gd`), and place your parts (`scripts/grabbable_part.gd`, a `Mesh` child and a collision shape, origin at the snap point) and slots (`scripts/snap_zone.gd`, an `Area3D` with a collision shape and a `SnapPoint` marker).
2. Put `scripts/missions/mission.gd` on the scene's root and set `mission_id` to `module.mission`.
3. Add the level to `data/modules.json`: its scene, `intro`, `success`, `scoring`, and every part (`type`, `name`) and slot (`accepts`, `name`, `hint`) by node path. Slots can also have:
   - `role`: what the part does, shown when it's installed
   - `stuck`: what to do at this step in plain words, for the "I'm stuck" button's first hint, when the slot's `name` is a step ("side panel screws out") rather than a place
   - `requires`: other slots that must be filled first (a part dropped too early is a mistake, and the panel says what comes first)
   - `pass_through: true`: the part is placed here but stays free to move on, so it can go through several stages, like data moving through the computer
   - `capacity`: how many parts fill it (a job queue); they sit side by side along the SnapPoint's x axis
   - `working: true`: a part that isn't broken. It takes nothing (so no `accepts`), isn't on the checklist, and turns any part away with its hint
   - `swappable: true`: a full slot still takes a part of its type, and the part that was in it goes back home. Slots that needed it filled first are emptied too
   - `compat`: a rule in `scripts/parts/compatibility.gd` (`cpu_socket`, `ram_type`, `storage_slot`, `gpu_plug`, `enough_power`, or `power` for both power rules). A part of the right type is also checked against the parts in the slots this one `requires`, and the rule's message is shown when it fails

   A zone with a child node named `Replaced` (the old part's mesh) hides it once the zone is full.

   The "I'm stuck" button is beside the panel. When something stands there (a monitor, a job board), `"stuck_button": "under"` puts it under the panel.

   A network level also gives the links the player adds as `stuck_links`, `[device, device]` pairs, so the "I'm stuck" hints name the same way through as the level does.

   A level can also have `"on_complete": "boot"` with `"boot_lines"` (a list of text). When its last slot is filled, the scene's monitor screen (a node named `MonitorScreen` using `scripts/parts/monitor_screen.gd`) shows the lines one after another before the success panel comes up, and the last line stays on the screen. A level can also give `"monitor"` text for that screen: `start` is shown from the beginning (a PC that is already on) and `linked` once the screen's `link_light` comes on. The first line of each is its heading. `fault` is instead of `start` for a PC that can't start: lines on a dark screen, and `"beeps": "long"` with it gives three long beeps. A slot's `beeps` (`short` or `long`) sounds when its part goes in, and a probe's when the multimeter tests it. A slot's `screen` is what the monitor shows when its part goes in: a list of text, `"off"` or a picture (`res://....png`). A slot's `hints` say something else than its `hint` to one kind of wrong part: `{"power_plug": "That end goes in the tower."}`.

   A level with `"teach_controls": true` always says how to move a part and how to leave, under its intro. Any level says it to a player who hasn't finished one yet. A slot that accepts `finger` is a button: a click or a touch presses it too.

   A level with `"catalog_parts": true` also uses parts from `data/parts_catalog.json`: a part whose `variant` is a catalog id (`cpu_mid`) takes its type, name, label and tier colour from there and needs no entry under `parts`. Its `parts` list still needs at least one entry of its own (the finger, in Build your own PC). `scoring` can have a `balanced_bonus` for levels that give one. The top score should stay at 100: the score API accepts 0 to 100.

   `"lesson_id"` makes it a level of a lesson on OCS: the lesson page's permalink, such as `"/csp/unit-4/build-a-pc"`. Its results then go to OCS too, and nothing else is needed. A challenge that's `like` another doesn't take that over.

   Ready-made pieces for a scene:
   - `scenes/parts/cable.tscn`: a cable with a grabbable plug at each end (`EndA`, `EndB`), listed in the registry like any other part. Set `fixed_end` for a device's own cable (one plug), and `fixed_end_b` as well for a cable that is already plugged in (only its wire).
   - `scripts/parts/link_light.gd`: a light that comes on once the slots in its `zones` are all filled. A monitor screen can watch one through `link_light` and then shows the registry's `monitor.linked` text.
   - `scenes/build_pc/parts_shelf.tscn`: a shelf with a CPU, RAM kit, storage drive, graphics card and power supply in each of the three tiers.
   - A `GrabPoint` marker on a big part whose origin is at one edge: in the headset, a hand reaches for the marker instead of the origin.
   - `body_size` on an `InfoPanel`: a smaller text size for a level with a long checklist.

   Levels play in the order they're listed.

No new code is needed for a level built from these fields. Build your own PC is the one level with a script of its own, `scripts/missions/build_pc_mission.gd`, which extends `mission.gd` for its monitor message, its bonus and its results card; `balanced_bonus` only does something there. If the registry and the scene disagree (a slot in one but not the other, a slot that accepts a type no part has), the game prints exactly what's wrong when it loads.

## Run the checks

From the repo folder, with `godot` meaning your Godot 4.7.2 binary (seventeen suites, then one run through the whole game):

```bash
godot --headless --import
godot --headless --script res://tests/run_tests.gd       # game: snap rules, levels, registry
godot --headless --script res://tests/run_drop_tests.gd  # every level with a real mouse: parts land where they are let go
godot --headless --script res://tests/run_mode_tests.gd  # cables, Set up a pre-built PC, Build your own PC
godot --headless --script res://tests/run_menu_tests.gd  # menus, Free Play, Story roadmap
godot --headless --script res://tests/run_save_tests.gd  # local saves
godot --headless --script res://tests/run_api_tests.gd   # score saving, against a fake server
godot --headless --script res://tests/run_account_tests.gd     # signing in with an OCS account, when things go wrong
godot --headless --script res://tests/run_words_tests.gd       # players read "level", and "lesson" only for the page on OCS
godot --headless --script res://tests/run_network_tests.gd     # Build a Network, the server rack, the Pi cluster
godot --headless --script res://tests/run_tool_tests.gd        # tools, the tool rack, Swap in an SSD, Reseat the cooler
godot --headless --script res://tests/run_open_world_tests.gd  # Open World: spawning, placing, the saved desk
godot --headless --script res://tests/run_hint_tests.gd        # "I'm stuck": hints in every level, the button, the count in the save
godot --headless --script res://tests/run_cloud_tests.gd       # Story Mode Cloud: servers, routes, packets, shared jobs
godot --headless --script res://tests/run_room_tests.gd        # the lab: the shelf, the clock, what fills up as you play
godot --headless --script res://tests/run_sound_tests.gd       # the sound effects, what plays them, and the volume setting
godot --headless --script res://tests/run_finale_tests.gd      # the three endings
godot --headless --script res://tests/run_perf_tests.gd        # light enough for the Quest: textures, lights, draw calls
godot --headless --script res://tests/run_troubleshoot_tests.gd  # Troubleshooting: every fault, its symptom and its fix, seeds
godot --headless --script res://tools/e2e_menu_flow.gd         # the menus to every mode and back, with real scene changes
```

Look for `ALL PASSED` at the end. Godot exits with 0 even if a test script fails to load, so the exit code alone isn't enough.

With the backend running, `tests/run_live_api_test.gd` does one real round trip (set the three `OCSVR_` variables above; without them it prints `SKIPPED`). It creates real sessions for that account. It also signs in as a player does, plays the first assigned level that isn't finished, and checks that it becomes done.

They check the registry (it loads, and bad data is caught with a clear message), the TrainingManager's states and scoring, the snap rules, and every level played through the real mouse grabber and camera. For example: a perfect run scores 100 with the right time, wrong drops show the slot's hint and cost points, a big part over several slots counts once, and changing `per_mistake` in the registry changes the score with no code change. Exit code 0 means all passed. A few `ERROR` lines are expected: they come from tests that feed in bad data on purpose.

## Rules for contributing

- Work on a branch and open a pull request into `main`; Aryan merges.
- Keep Godot at **4.7.2** so `project.godot` and the scene files don't churn between versions.
- `.godot/`, `/android/` and `build/` are ignored: every computer makes its own.
