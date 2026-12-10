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
- **Pointing reacts.** A button or tile under the mouse or controller ray gets lighter and grows slightly toward you. Pressing darkens it. Disabled controls are dim and don't react.
- **Same frame everywhere.** After the welcome screen, every page has:
  - the nav rail on the left: Home, Free Play, Story Mode, Open World, Settings
  - a header with Back on the left and the page title in the middle
  - a "Playing locally" chip on the right
- **Motion is short and quiet:**
  - a page fades and slides up a few pixels when it opens (about 180 ms)
  - hover grows in about 120 ms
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
| Glass | `GLASS_TINT`, `GLASS_ALPHA`, `GLASS_GRAIN`, `RIM` | `#161C28` at 82% opacity, a 4% frosted grain, a white rim at 16% |
| Surfaces | `PANEL` (the glass when solid), `CARD`, `CARD_HOVER`, `CARD_PRESSED`, `LOCKED` | `#1A2130`, `#232B3B`, `#2C3647`, `#364154`, `#1E2533` |
| Text | `TEXT`, `MUTED`, `FAINT` | `#F3F5F8`, `#A9B1BF`, `#6E7787` (`FAINT` is never used for something you have to read) |
| Accent | `ACCENT`, `ACCENT_HOVER`, `ACCENT_PRESSED` | `#7FB2FF`, `#9AC3FF`, `#6399EA` |
| Main button | `PRIMARY`, `PRIMARY_HOVER`, `PRIMARY_PRESSED`, `ON_PRIMARY` | `#F3F5F8`, `#FFFFFF`, `#DCE1E8`, text `#121722` |
| Done | `DONE` | `#6FD39A` |
| Story path | `DONE_DEEP`, `ACCENT_DEEP`, `PATH_SHADOW`, `PATH_HALO`, `PATH_AHEAD`; `PATH_STEP`, `PATH_STEP_NEXT`, `PATH_ROW`, `PATH_SWAY`, `PATH_LABEL_WIDTH`, `PATH_TRAIL_WIDTH`, `PATH_LIP` | lips `#3F9E69` and `#4F7FC4`, black at 35% under a locked step, accent at 30% round the next step, white at 26% for the trail ahead; steps 100 px (the next one 120), a row every 148 px, a swing of 150 px each way |
| Room | `ROOM_BG`, `ROOM_FLOOR`, `ROOM_RING` | `#0E1420`, `#1A2232`, accent at 35% |
| Type | `SIZE_DISPLAY`, `SIZE_TITLE`, `SIZE_HEADING`, `SIZE_BODY`, `SIZE_SMALL`, `SIZE_CAPTION` | 88, 60, 44, 32, 26, 22 px (the menu screen is 1000 px per meter) |
| Spacing | `SPACE_XS` … `SPACE_XL` | 8, 12, 20, 32, 48 px |
| Corners | `RADIUS_SM`, `RADIUS`, `RADIUS_LG`, `RADIUS_PILL` | 14, 22, 36 px, fully round |
| Motion | `MOTION_FAST`, `MOTION`, `HOVER_SCALE` | 0.12 s, 0.18 s, ×1.035 |

Every text color has at least 4.5:1 contrast on what it sits on; `tests/run_menu_tests.gd` checks this.

## Kinds of controls

| Control | Helper | States |
|---|---|---|
| Main, normal and quiet pill buttons | `primary_button()`, `secondary_button()`, `quiet_button()` | normal, hover (lighter, grows), pressed, focus, disabled |
| Image tile (mode, chapter, task) | `tile()` | the same five |
| Nav rail item | `nav_item()` | selected (accent bar and text), plus the same five |
| Chip (topic, difficulty, "Done", "Locked") | `tag()` | none: it's a label |
| Choice (Settings) | `choice()` | a row of pills; the chosen one is the main kind |
| Progress bar | `progress()` | none |
| Page header | built in `menu.gd` from the helpers above | |
| Story path step | `scripts/ui/story_path.gd` | done (green, check), next (bigger, accent, play mark, halo and a Start pill), locked (dark, lock), planned (dashed ring); done and next grow on hover |

## Speed on the Quest

The frosted look is cheap on purpose:
- a tinted, see-through quad
- a static grain texture
- a rounded-corner rim in one small shader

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
- Each act ends with a star, lit once every playable task in it is done.
- The page opens scrolled to the next step. Every mark is drawn in code; no outside images.

| | |
|---|---|
| ![Story: IRL path](story_path/roadmap_irl.png) | ![Story: Cloud path](story_path/roadmap_cloud.png) |

## Instruction panel (Phase 7)

The panel in every mission (`scripts/ui/info_panel.gd`) is in the same glass look as the menus, and its sizes and colors are `INFO_*` constants in `menu_theme.gd`.

- **Title row:** the task's picture (104 px), the act's name in small muted text over the title, and the steps' count with a thin bar on the right.
- **Steps:** a green circle with a tick for a done step, an accent ring with a dot on a soft accent band for the step you're on, and a faint ring for the rest. Done and waiting steps are muted, and the current step is full white.
- **Hint:** a quiet box (`SURFACE`) right under the current step, in muted text a little smaller than the steps.
- **Miss:** a soft red band (`MISS_SOFT`) with a red cross icon (`MISS`) under the steps. It fades out after 4 seconds (0.4 s, or at once with Reduce motion).
- **Success:** the rim and title turn `DONE` green, and the score, time and mistakes are three soft green tiles (`DONE_SOFT`).
- **Fitting:** the steps shrink from the panel's `body_size` down to 26 px, then fold.

| | |
|---|---|
| ![Steps and the hint](info_panel/steps_and_hint.png) | ![A miss](info_panel/miss.png) |
| ![The success screen](info_panel/success.png) | ![A long checklist](info_panel/long_checklist.png) |

![The panel in the room](info_panel/in_the_room.png)
