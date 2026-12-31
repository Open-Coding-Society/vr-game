# OCS VR menu style (Phase 6)

The menus should look like a finished Quest store app, not a test prototype: calm, dark frosted-glass panels floating in the room, big readable text, one accent color, and controls that react when you point at them. This file describes the look in words and lists every scale. **The values live in one place, `scripts/ui/menu_theme.gd`;** pages and panels build their controls through its helpers and never write a color or size of their own.

## The look in words

- **Glass panels.** Every menu screen is a dark, slightly see-through panel floating in the room. You can faintly see the room behind it, softened by a fine frosted grain. The panel has soft rounded corners and a thin light rim around its edge, and lots of space inside.
- **One accent.** A calm azure marks what's selected, what's next and what you're pointing at. Everything else is white or soft gray text on glass. Green appears only for "done".
- **Text first.** Large, calm type with a clear scale (title, heading, body, small). Nothing important is smaller than "small", and gray text is only used for secondary lines.
- **Buttons are pills,** in three kinds:
  - *main*: a light fill with dark text. At most one per screen.
  - *normal*: a soft glass fill with a faint rim.
  - *quiet*: text only, with a soft fill on hover.
- **Tiles** are big rounded cards with an image on top, used for modes, chapters and tasks.
- **Pointing reacts.** A button or tile under the mouse or controller ray gets lighter, and a tile grows slightly toward you. Pressing darkens it. Disabled controls are dim and don't react.
- **Same frame everywhere.** After the welcome screen, every page has:
  - the nav rail on the left: Home, Free Play, Story Mode, Open World, Settings (and Assigned, when something is)
  - a header with Back on the left and the page title in the middle
  - a "Playing locally" or "Signed in: ..." chip on the right (a long user ID ends in "..."). It's the OCS user ID, and "Use your OCS account" when the login was for an older OCS VR account
- **Motion is short and quiet:**
  - a page fades and slides up a few pixels when it opens (about 180 ms)
  - a tile grows in about 120 ms
  - nothing bounces or spins
  - "Reduce motion" in Settings turns all of it off
- **The room behind** is a deep navy lobby with a soft floor and a faint accent ring, so the glass reads as glass.

**It must not look like:**
- a website pasted into VR
- "AI-made" design: rainbow gradients, neon glow, emoji icons, or each page in a different style

We take the *feel* of the Quest home menus, not their assets. No Meta or Oculus images, icons, fonts or exact layouts.

## Scales (`menu_theme.gd`)

| Kind | Names | Values |
|---|---|---|
| Glass | `GLASS_TINT`, `GLASS_ALPHA`, `GLASS_GRAIN`, `GLASS_SHEEN`, `RIM` | `#141B2A` at 95% opacity, a 1.5% frosted grain, 3% lighter along the top, a white rim at 24% |
| Surfaces | `SURFACE`, `SURFACE_HOVER`, `SURFACE_PRESSED`, `TAG_FILL`, `BORDER` (what is drawn: white, see-through) | 7%, 12%, 17%, 9%, 18% |
| Surfaces over the solid panel | `PANEL` (the glass when solid), `CARD`, `CARD_HOVER`, `CARD_PRESSED`, `LOCKED` | `#1A2130`, `#2A3140`, `#333B4A`, `#3C4453`, `#161C28` |
| Text | `TEXT`, `MUTED`, `FAINT` | `#F3F5F8`, `#B4BBC8`, `#6E7787` (`FAINT` is never used for something you have to read) |
| Accent | `ACCENT`, `ACCENT_HOVER`, `ACCENT_PRESSED` | `#7FB2FF`, `#9AC3FF`, `#6399EA` |
| Main button | `PRIMARY`, `PRIMARY_HOVER`, `PRIMARY_PRESSED`, `ON_PRIMARY` | `#F3F5F8`, `#FFFFFF`, `#DCE1E8`, text `#121722` |
| Done | `DONE` | `#6FD39A` |
| Story path | `DONE_DEEP`, `ACCENT_DEEP`, `PATH_SHADOW`, `PATH_HALO`, `PATH_AHEAD`; `PATH_STEP`, `PATH_STEP_NEXT`, `PATH_ROW`, `PATH_SWAY`, `PATH_LABEL_WIDTH`, `PATH_TRAIL_WIDTH`, `PATH_LIP` | lips `#3F9E69` and `#4F7FC4`, black at 35% under a locked step, accent at 30% round the next step, white at 26% for the trail ahead; steps 100 px (the next one 120), a row every 148 px, a swing of 150 px each way |
| Bench | `BENCH_COLOR`, `BENCH_MARK`, `BENCH_LIGHT`, `BENCH_LIGHT_ENERGY`, `BENCH_TAPE`, `BENCH_LABEL`; `BENCH_RADIUS`, `BENCH_TOP`, `BENCH_THICK`, `BENCH_STEM`, `BENCH_FOOT` | table `#36435A`, rings in the accent, a white light with a little blue, the box's tape `#8F6636` and label `#F4F1EA`; a table 62 cm across and 1 m high |
| Act badge | `BADGE` | 72 px |
| Room | `ROOM_BG`, `ROOM_FLOOR`, `ROOM_RING` | `#0E1420`, `#1F2838`, accent at 35% |
| Type | `SIZE_DISPLAY`, `SIZE_TITLE`, `SIZE_HEADING`, `SIZE_BODY`, `SIZE_SMALL`, `SIZE_CAPTION` | 88, 60, 44, 32, 26, 22 px (the menu screen is 1000 px per meter) |
| Spacing | `SPACE_XS` … `SPACE_XL` | 8, 12, 20, 32, 48 px |
| Corners | `RADIUS_SM`, `RADIUS`, `RADIUS_LG`, `RADIUS_PILL` | 14, 22, 36 px, fully round |
| Motion | `MOTION_FAST`, `MOTION`, `HOVER_SCALE` | 0.12 s, 0.18 s, ×1.035 |

Every text color has at least 4.5:1 contrast on what it sits on, up to a tag on a card along the top of the glass, where it is lightest; `tests/run_menu_tests.gd` checks this.

The glass shader mixes colors as the plain numbers above, the way Godot's 2D does, so a surface looks the same on the glass as in the flat page.

## Kinds of controls

| Control | Helper | States |
|---|---|---|
| Main, normal and quiet pill buttons | `primary_button()`, `secondary_button()`, `quiet_button()` | normal, hover (lighter), pressed, focus, disabled |
| Image tile (mode, chapter, task) | `tile()` | the same five |
| Nav rail item | `nav_item()` | selected (accent bar and text), plus the same five |
| Chip (topic, difficulty, "Locked") | `tag()` | none: it's a label |
| Green chip ("Done", "Saved: ...") | `done_tag()` | none; its tick is drawn, because the font's tick is an emoji on some computers |
| Scroll bar | `scroll()` | 14 px wide, 8 px from the list; normal, hover, pressed |
| Choice (Settings, tabs) | `selected_button()`, `choice()` | a row of pills; the chosen one has the accent tint and rim, dimmer when it can't be used |
| Progress bar | `progress()` | none |
| Stars on a task | `star_row()` | one to three lit (`ACCENT`), the rest `FAINT`; drawn, like the tick |
| Act badge | `StoryPath.badge()` | earned (green, the act's number on a dark star, the day) or empty (dark, an outline) |
| Page header | built in `menu.gd` from the helpers above | |
| Story path step | `scripts/ui/story_path.gd` | done (green, check), next (bigger, accent, play mark, halo and a Start pill), locked (dark, lock), planned (dashed ring); done and next grow on hover |

## Speed on the Quest

The frosted look is cheap on purpose:
- a tinted, see-through quad
- a static grain texture
- a rounded-corner rim in one small shader

A panel is drawn again only when something on it changes: a level's panel for a few frames after a change, a menu for 0.7 s after a page, the pointer or a click, then five times a second, and never while it's hidden.

There's no real-time blur of the room behind it. One switch, `MenuTheme.solid`, makes every panel solid. It's for the Quest if the VR test shows the see-through panels cost too much, and "Reduce transparency" in Settings turns it on for players who prefer it.

## Before

The menus at the start of Phase 6 (`docs/phase6/before/`):

| | |
|---|---|
| ![Home](phase6/before/home.png) | ![Mode picker](phase6/before/modes.png) |
| ![Free Play](phase6/before/free_play_computer.png) | ![Story Mode](phase6/before/story.png) |
| ![Story: IRL](phase6/before/roadmap_irl.png) | ![Settings](phase6/before/settings.png) |

## After

The same pages with the Phase 6 look (`docs/phase6/after/`, made with `tools/screenshot_menus.gd -- out=build/after_raw`, room view, scaled to 960 × 540):

| | |
|---|---|
| ![Home](phase6/after/home.png) | ![Mode picker](phase6/after/modes.png) |
| ![Free Play](phase6/after/free_play_computer.png) | ![Story Mode](phase6/after/story.png) |
| ![Story: IRL](phase6/after/roadmap_irl.png) | ![Settings](phase6/after/settings.png) |

## Story path

Story Mode's roadmap is one winding path down the page, act by act (`scripts/ui/story_path.gd`), in place of Phase 6's grid of cards:
- Each act opens with a banner: ACT N over its name, and how much of it is done, Done, or Coming soon.
- Each task is a round step. The trail swings left and right of the middle; it's green behind you, the accent into the next step, and dashed ahead.
- Each act ends with a star, lit once every playable task in it is done. It's then the act's badge: its number, the day and the stars.
- A done step has its stars under its name. The line over the path says once what they mean.
- A chapter's ending is one more step after the last act that can be played. It shows once `data/story.json` names a scene that exists (`"finale"`, with a `"finale_title"`): locked until the chapter is done, then the next step, then done but still playable. The Bridge card works the same way, with a `"finale_text"` for when it's open.
- The page opens scrolled to the next step. Every mark is drawn in code; no outside images.

| | |
|---|---|
| ![Story: IRL path](story_path/roadmap_irl.png) | ![Story: Cloud path](story_path/roadmap_cloud.png) |

## Rewards

| | |
|---|---|
| ![Story Mode's badges](polish/story_badges.png) | ![Stars on the path](polish/roadmap_stars.png) |
| ![Continue](polish/modes_continue.png) | ![Settings](polish/settings_sound.png) |

- **Stars:** one for finishing, two for 80 points, three for 100. They're on Free Play's tiles, the path and the Story Mode cards.
- **Days:** one quiet line, "3 days in a row. 12 days played." Days in a row are said from two on. A broken streak is never mentioned.
- **Continue** on Choose how to play is the page's one main button. New players, and those who have finished both chapters, don't see it.

## The first screen after signing in

![Where a new player starts](polish/modes_start.png)

- **It opens by itself.** After a sign-in the account's page shows for a moment, while the saved game comes in, and then Choose how to play. It stays when something is wrong, or there's a line about an older account to read.
- **One short line on each card** says what that way to play is for.
- **"New here?"** is in the place Continue has later: where to start, and a Start button that opens that level. Story Mode's card says "Start here" too. Both go once a Story step is done.
- With a level assigned, only that line is there, as before.
- **One word:** what a player does is a "level", everywhere they read. A "lesson" is only the page on OCS. `tests/run_words_tests.gd` looks for the old words.
- **Settings > Stars and streak: Hide** takes the stars, badges and days away.

## Assigned

- **Choose how to play** has one line for the assigned level that's due first. Its Start is the page's main button only when Continue isn't there. The cards' pictures get smaller when the lines over them need the room.
- **The Assigned page** has a row for each: picture, name, due date, class and note on the left; status, scores and what a press does on the right. The whole row is the button.
- **Calm about dates.** Past its date it says "Was due Monday 3:00 PM. You can still do it." in the ordinary text color, never in red.
- **Offline** one amber line says when the list is from.

| | |
|---|---|
| ![Assigned](polish/assigned.png) | ![Offline](polish/assigned_offline.png) |

## The bench beside the menu

Two small round tables in the menu room show what the player has done (`scripts/menus/menu_bench.gd`; which piece belongs to which task is in `data/bench.json`). On the left, a shipping box becomes a PC that fills in with the IRL tasks. On the right, each finished Cloud task puts a server tower on its ring.

| New | Half way | Everything |
|---|---|---|
| ![A new player](polish/menu_bench_start.png) | ![Half way](polish/menu_bench_half.png) | ![Everything done](polish/menu_bench_full.png) |

![In the headset](polish/menu_bench_headset.png)

- **Only to look at.** Nothing turns or can be grabbed, and the pointer goes past it.
- **Real size.** The PC is its real size; the towers are the size they are in the Cloud levels.
- **Clear of the menu.** On a laptop the tables stand as near as fits between the menu and the window's edge, and move when the window changes shape. In a window with no room (4 by 3, 3 by 2) there's no bench. In the headset they stand 2.2 m away, 43 degrees to each side.
- **Light.** One spot light without a shadow for each table, on a layer of its own, so it lights nothing else. A piece can ask for a stronger one with `"light"`: the PC is nearly black.
- **Cheap.** A full bench is about 30 draw calls. The models load on another thread, so the menu doesn't wait for them.
- **Settings > Room extras: Hide** puts it away. It's also away while the desk is lined up, so it never stands over the player's real desk.

## Instruction panel (Phase 7)

The panel in every level (`scripts/ui/info_panel.gd`) is in the same glass look as the menus, and its sizes and colors are `INFO_*` constants in `menu_theme.gd`.

- **Title row:** the task's picture (104 px), the act's name in small muted text over the title, and the steps' count with a thin bar on the right.
- **Steps:** a green circle with a tick for a done step, an accent ring with a dot on a soft accent band for the step you're on, and a faint ring for the rest. Done and waiting steps are muted, and the current step is full white.
- **Hint:** a quiet box (`SURFACE`) right under the current step, in muted text a little smaller than the steps.
- **Miss:** a soft red band (`MISS_SOFT`) with a red cross icon (`MISS`) under the steps. It fades out after 4 seconds (0.4 s, or at once with Reduce motion).
- **Success:** the rim and title turn `DONE` green, and the score, time and mistakes are three soft green tiles (`DONE_SOFT`). Under what the level taught, a small muted footer says where the game goes next and how the score was saved.
- **How long it stays:** 4 seconds plus a third of a second for each word, at least 6. "Back to menu" goes on at once.
- **Fitting:** the steps shrink from the panel's `body_size` down to 26 px, then fold. The success screen's words shrink too, down to 32 px with big number tiles, then with tiles one line high.
- **Backing:** the glass sits on a solid backing here, because levels have light walls.

| | |
|---|---|
| ![Steps and the hint](info_panel/steps_and_hint.png) | ![A miss](info_panel/miss.png) |
| ![The success screen](info_panel/success.png) | ![A long checklist](info_panel/long_checklist.png) |

![The panel in the room](info_panel/in_the_room.png)
