extends RefCounted
## The menus' look (Phase 6, docs/MENU_STYLE.md): dark frosted-glass panels
## floating in the room, white and soft-gray text, one calm azure accent, pill
## buttons and big image tiles. Every color, size, corner, spacing, glass and
## motion value lives here; pages and panels build their controls through
## these helpers, so the style lives in one place.

# ---------------------------------------------------------------- color

## The glass: a dark tint the room shows faintly through, a fine frosted
## grain, and a thin light rim (scripts/ui/menu_screen_3d.gd draws it).
const GLASS_TINT := Color("#141B2A")
## See-through enough to notice, not enough to read past: Open World's walls and
## a player's own room are bright, and at 80% they washed the words out.
const GLASS_ALPHA := 0.95
## The frost: how strong, and how big its soft cells are (meters).
const GLASS_GRAIN := 0.015
const GLASS_GRAIN_CELL := 0.004
## A faint sheen toward the panel's top, added to its brightness.
const GLASS_SHEEN := 0.03
const RIM := Color(1, 1, 1, 0.24)
## The rim's width and how far the panel's edge sits inside its quad, so the
## edge is anti-aliased (pixels); the rim is brighter along the top.
const RIM_WIDTH := 3.0
const GLASS_INSET := 2.0
const RIM_TOP := 1.9
const RIM_BOTTOM := 0.5

## The panel as it looks when solid (and what text sits on): the glass with
## the room fully hidden.
const PANEL := Color("#1A2130")
## Raised surfaces on the glass (cards, tiles, normal buttons) are see-through
## too: SURFACE is what's drawn. CARD is how a surface looks over the solid
## panel, the color text contrast is checked against.
const SURFACE := Color(1, 1, 1, 0.07)
const SURFACE_HOVER := Color(1, 1, 1, 0.12)
const SURFACE_PRESSED := Color(1, 1, 1, 0.17)
const CARD := Color("#2A3140")
const CARD_HOVER := Color("#333B4A")
const CARD_PRESSED := Color("#3C4453")
## A step or tile that can't be used yet: darker than the glass.
const LOCKED := Color("#161C28")
const LOCKED_SURFACE := Color(0, 0, 0, 0.18)
## Fully see-through: no fill or no edge.
const CLEAR := Color(0, 0, 0, 0)
## A tag's fill, over a card or the glass.
const TAG_FILL := Color(1, 1, 1, 0.09)
## Thin edges: card borders, the rail's divider.
const BORDER := Color(1, 1, 1, 0.18)
## The screen behind the panels inside a scroll bar's track.
const BG := Color(1, 1, 1, 0.04)

const TEXT := Color("#F3F5F8")
## Secondary text: descriptions, captions.
const MUTED := Color("#B4BBC8")
## Decoration only (numbers on locked steps), never text you must read.
const FAINT := Color("#6E7787")

## The one accent: what's selected, what's next, what's pointed at.
const ACCENT := Color("#7FB2FF")
const ACCENT_HOVER := Color("#9AC3FF")
const ACCENT_PRESSED := Color("#6399EA")
## The accent as a soft fill (a selected rail item or choice, the next
## roadmap step), and that fill over the panel (for contrast checks).
const ACCENT_SOFT := Color(0.498, 0.698, 1.0, 0.18)
const ACCENT_SOFT_ON_PANEL := Color("#2C3B53")

## The main button on a screen: a light pill with dark text.
const PRIMARY := Color("#F3F5F8")
const PRIMARY_HOVER := Color("#FFFFFF")
const PRIMARY_PRESSED := Color("#DCE1E8")
const ON_PRIMARY := Color("#121722")

## Done, and only done.
const DONE := Color("#6FD39A")
const DONE_SOFT := Color(0.435, 0.827, 0.604, 0.16)

## The Story path's own shades: a step's lip under the done and next colors,
## the shadow under a locked step, the glow round the next step, and the
## trail still ahead (faint, so the done part reads as the way you came).
const DONE_DEEP := Color("#3F9E69")
const ACCENT_DEEP := Color("#4F7FC4")
const PATH_SHADOW := Color(0, 0, 0, 0.35)
const PATH_HALO := Color(0.498, 0.698, 1.0, 0.3)
const PATH_AHEAD := Color(1, 1, 1, 0.26)

## The menu room behind the panels: a deep navy lobby, lighter overhead, a
## soft floor and a faint accent ring.
const ROOM_BG := Color("#0E1420")
const ROOM_FLOOR := Color("#1F2838")
const ROOM_AMBIENT := Color("#5A6680")
const ROOM_RING := Color(0.498, 0.698, 1.0, 0.35)
## The two stands beside the menu (scripts/menus/menu_bench.gd): their colors,
## their light, and their size in meters.
const BENCH_COLOR := Color("#36435A")
const BENCH_MARK := Color("#7FB2FF")
const BENCH_LIGHT := Color("#EEF3FF")
const BENCH_LIGHT_ENERGY := 2.2
const BENCH_TAPE := Color("#8F6636")
const BENCH_LABEL := Color("#F4F1EA")
const BENCH_RADIUS := 0.31
const BENCH_TOP := 1.0
const BENCH_THICK := 0.022
const BENCH_STEM := 0.035
const BENCH_FOOT := 0.2

# ---------------------------------------------------------------- sizes

## Type, in pixels on a menu screen (1000 px per meter).
const SIZE_DISPLAY := 88
const SIZE_TITLE := 60
const SIZE_HEADING := 44
const SIZE_BODY := 32
const SIZE_SMALL := 26
const SIZE_CAPTION := 22

const SPACE_XS := 8
const SPACE_SM := 12
const SPACE_MD := 20
const SPACE_LG := 32
const SPACE_XL := 48

const RADIUS_SM := 14
const RADIUS := 22
const RADIUS_LG := 36
const RADIUS_PILL := 999
const BORDER_WIDTH := 2

## Button heights: normal, and the compact kind in rows.
const BUTTON_HEIGHT := 84
const BUTTON_HEIGHT_SMALL := 64
## Labels on compact controls (tabs, rail items, roadmap steps).
const SIZE_LABEL := SIZE_SMALL + 2

## Layout sizes the pages share (pixels on a menu screen).
const TAB_SIZE := Vector2(220, BUTTON_HEIGHT_SMALL)
const TASK_COLUMNS := 3
## A task picture is 460 x 300: this height gives its box the same shape.
const TASK_IMAGE_HEIGHT := 218
## How wide a scroll bar is: enough to see, and to hold with a ray.
const SCROLL_WIDTH := 14
## The space between a list and its scroll bar (it takes the pointer too).
const SCROLL_GAP := 8
## The longest a header chip ("Signed in: ada") gets before it ends in "...".
const CHIP_MAX := 300
## Room for two lines of body text.
const TWO_LINES_BODY := 2 * SIZE_BODY + SPACE_SM
## The Story path (scripts/ui/story_path.gd): round steps on one winding
## trail. A step's size (the next one is bigger), the room each step's row
## takes, how far the trail swings left and right of the middle, how wide a
## step's title may run, the trail's width, and the darker lip under a step
## that makes it read as a button you can press.
const PATH_STEP := 100
const PATH_STEP_NEXT := 120
const PATH_ROW := 148
const PATH_SWAY := 150
const PATH_LABEL_WIDTH := 360
const PATH_TRAIL_WIDTH := 10.0
const PATH_LIP := 7.0
## An act's badge on the Story Mode page.
const BADGE := 72
## How tall a mode or chapter tile's image is, for pictures of 860 x 680.
const CARD_IMAGE_HEIGHT := 266
## Open World (Phase 8): the spawn panel's category rail, its tiles (columns,
## picture height, the space a tile's name takes). The wrist menu is smaller: fewer columns and caption text.
const WORLD_RAIL_WIDTH := 270
const WORLD_COLUMNS := 3
const WORLD_TILE_IMAGE := 96
const WORLD_TILE_HEIGHT := 214
const WRIST_COLUMNS := 2
const WRIST_BUTTON_HEIGHT := 60
## Open World's labels in the room: the name over a pointed-at part and a
## note that says why a part didn't fit. Pixel size is meters per pixel.
const WORLD_LABEL_SIZE := 30
const WORLD_LABEL_OUTLINE := 10
const WORLD_LABEL_PIXEL := 0.00032
const WORLD_NOTE_COLOR := Color("#FFD38A")
## The in-mission instruction panel (scripts/ui/info_panel.gd, Phase 7): the
## task picture's side, the act name and count size, the steps' spacing, the
## hint's and miss's smallest text, the success numbers, and a miss's color.
const INFO_ICON := 104
const INFO_RADIUS := 24
const INFO_GAP := 24
const INFO_STEP_GAP := 2
const INFO_ROW_PAD := 10
const INFO_ROW_PAD_Y := 4
const INFO_PROGRESS_WIDTH := 170
const INFO_ACT_SIZE := SIZE_SMALL
const INFO_NOTE_SIZE := SIZE_SMALL
const INFO_NOTE_MIN := 24
## The success screen's last lines, the biggest first, and how much smaller than
## the words above they are at least.
const INFO_FOOTER_SIZES := [30, 28, 26, INFO_NOTE_MIN]
const INFO_FOOTER_LESS := 1
const INFO_STAT_SIZE := SIZE_HEADING
## The success screen's numbers when its words need the room, and the size
## the words shrink to before that happens.
const INFO_STAT_SIZE_SMALL := SIZE_BODY
const INFO_BODY_EASY := SIZE_BODY
const INFO_MARK := 30
## How long a miss takes to fade out once its time is up (seconds).
const INFO_FADE := 0.4
const MISS := Color("#FF8A80")
const MISS_SOFT := Color(1.0, 0.541, 0.502, 0.16)
## The on-screen keyboard's keys (Phase 16, the Log in page), in pixels.
const KEY_SIZE := 64

# ---------------------------------------------------------------- motion

const MOTION_FAST := 0.12
const MOTION := 0.18
## How much a pointed-at tile grows, and how far a page slides in.
const HOVER_SCALE := 1.035
const PAGE_SLIDE := 14.0

# ---------------------------------------------------------------- switches

## The solid fallback: every glass panel is drawn fully solid, with no room
## showing through (for the Quest if the VR test shows the see-through
## panels cost too much). "Reduce transparency" in Settings sets it too.
static var solid := false
## "Reduce motion" in Settings: no fades, slides or hover growth.
static var reduce_motion := false

## Where finished menu images go. Until a file is there, a placeholder shows.
## The list of images is in docs/IMAGES_NEEDED.md.
const IMAGE_DIR := "res://ui/images/"


## The glass's color now: see-through, or solid with the fallback on.
static func glass_color() -> Color:
	return PANEL if solid else Color(GLASS_TINT, GLASS_ALPHA)


## Turns the solid fallback on or off and updates every glass screen that's
## open (menu_screen_3d.gd puts them in a group).
static func set_solid(on: bool, tree: SceneTree) -> void:
	solid = on
	if tree:
		tree.call_group(&"menu_glass_screens", "refresh_glass")


## How long a motion lasts, or 0 with Reduce motion on.
static func motion(seconds := MOTION) -> float:
	return 0.0 if reduce_motion else seconds


# ---------------------------------------------------------------- pieces

static func box(fill: Color, border := BORDER, radius := RADIUS, margin := SPACE_LG) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(BORDER_WIDTH if border.a > 0.0 else 0)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	s.anti_aliasing = true
	return s


## A screen's page frame. The glass behind it is the screen's own surface
## (menu_screen_3d.gd), so the frame only gives the page its inner margin.
static func panel() -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxEmpty.new()
	s.set_content_margin_all(SPACE_XL)
	p.add_theme_stylebox_override("panel", s)
	return p


static func label(text: String, size := SIZE_BODY, color := TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## A light pill for the main action on a screen.
static func primary_button(text: String) -> Button:
	return _button(text, PRIMARY, PRIMARY_HOVER, PRIMARY_PRESSED, ON_PRIMARY, Color(0, 0, 0, 0))


## A glass pill for every other action.
static func secondary_button(text: String) -> Button:
	return _button(text, SURFACE, SURFACE_HOVER, SURFACE_PRESSED, TEXT, BORDER)


## A pill for the chosen one of several (a tab, a setting): an accent tint
## and rim, so the white main button stays the one main action on a screen.
## When it can't be used (a headset setting on a laptop) it still shows which
## one is chosen, dimmer.
static func selected_button(text: String) -> Button:
	var b := _button(text, ACCENT_SOFT, ACCENT_SOFT, ACCENT_SOFT, TEXT, ACCENT)
	b.add_theme_stylebox_override("disabled", box(Color(ACCENT_SOFT, ACCENT_SOFT.a * 0.5), Color(ACCENT, 0.4), RADIUS_PILL, SPACE_LG))
	_flatten(b)
	b.add_theme_color_override("font_disabled_color", MUTED)
	return b


static func _button(text: String, fill: Color, hover: Color, pressed: Color, font: Color, border: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", SIZE_BODY)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, font)
	b.add_theme_color_override("font_disabled_color", FAINT)
	b.add_theme_stylebox_override("normal", box(fill, border, RADIUS_PILL, SPACE_LG))
	b.add_theme_stylebox_override("hover", box(hover, border, RADIUS_PILL, SPACE_LG))
	b.add_theme_stylebox_override("pressed", box(pressed, border, RADIUS_PILL, SPACE_LG))
	b.add_theme_stylebox_override("disabled", box(LOCKED_SURFACE, Color(0, 0, 0, 0), RADIUS_PILL, SPACE_LG))
	_flatten(b)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	return b


## Little room above and below the words, so a button is as tall as its
## minimum size says (a pill), not taller (an oval).
static func _flatten(b: Button) -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := b.get_theme_stylebox(state) as StyleBoxFlat
		style.content_margin_top = SPACE_XS
		style.content_margin_bottom = SPACE_XS


## The interim tile shown for an image that isn't made yet (ui/images/).
const PLACEHOLDER_IMAGE := "placeholder"


## The menu pictures loaded so far. Kept, because a page's pictures would go
## with the page and be read from disk again each time it opens.
static var _pictures := {}


static func _picture(path: String) -> Texture2D:
	if not _pictures.has(path):
		_pictures[path] = load(path)
	return _pictures[path]


## A menu image by name (e.g. "mode_free_play"), sized `size` pixels. Shows
## res://ui/images/<name>.png when it exists, otherwise the interim placeholder tile
## (PLACEHOLDER_IMAGE), named after the image it stands in for.
static func image(name: String, size: Vector2) -> Control:
	var path := IMAGE_DIR + name + ".png"
	if ResourceLoader.exists(path):
		# A rounded panel that clips the picture to its shape, so every image
		# gets the menus' rounded corners, whatever its file looks like.
		var frame := PanelContainer.new()
		frame.name = "Image_" + name
		frame.custom_minimum_size = size
		frame.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
		frame.add_theme_stylebox_override("panel", box(Color.WHITE, Color(0, 0, 0, 0), RADIUS - 6, 0))
		var t := TextureRect.new()
		t.texture = _picture(path)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		frame.add_child(t)
		return frame
	# Not made yet: the generic interim tile (a picture icon on the same cream
	# as the other interim images), so the card still looks finished. Its
	# node name, and the "image_name" meta, still say which image is missing
	# (docs/IMAGES_NEEDED.md lists them all).
	var stand_in := IMAGE_DIR + PLACEHOLDER_IMAGE + ".png"
	var p := PanelContainer.new()
	p.name = "Placeholder_" + name
	p.set_meta("image_name", name)
	p.custom_minimum_size = size
	p.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	p.add_theme_stylebox_override("panel", box(Color.WHITE, Color(0, 0, 0, 0), RADIUS - 6, 0))
	if ResourceLoader.exists(stand_in):
		var t := TextureRect.new()
		t.texture = _picture(stand_in)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		p.add_child(t)
	return p


## A small rounded tag, e.g. a topic or "Done". It stays the size of its
## text: a row or column it sits in can't stretch it into a wide or tall blob.
## `longest` (pixels, 0 for no limit) ends a longer text in "...".
static func tag(text: String, fill := TAG_FILL, font := MUTED, longest := 0) -> PanelContainer:
	var p := PanelContainer.new()
	var pill := box(fill, Color(0, 0, 0, 0), RADIUS_PILL, 0)
	pill.content_margin_left = SPACE_MD
	pill.content_margin_right = SPACE_MD
	pill.content_margin_top = 8
	pill.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", pill)
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := label(text, SIZE_SMALL, font)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if longest > 0 and l.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE_SMALL).x > longest:
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.custom_minimum_size.x = longest
	p.add_child(l)
	return p


## A green tag with a tick in front: "Done", "Saved: ...".
static func done_tag(text: String) -> PanelContainer:
	var p := tag(text, DONE_SOFT, DONE)
	var words := p.get_child(0)
	p.remove_child(words)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", SPACE_XS)
	row.add_child(Tick.new())
	row.add_child(words)
	p.add_child(row)
	return p


## The tick in done_tag(), drawn: the font's own tick is a color emoji on some
## computers.
class Tick extends Control:
	func _init() -> void:
		name = "Tick"
		custom_minimum_size = Vector2(SIZE_CAPTION, SIZE_CAPTION)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		draw_polyline(PackedVector2Array([Vector2(0.08, 0.55) * size, Vector2(0.38, 0.84) * size, Vector2(0.94, 0.18) * size]),
			DONE, size.x * 0.15, true)


## A vertical scroll area with a slim, quiet scrollbar.
static func scroll() -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var bar := s.get_v_scroll_bar()
	# A slim pill and no track, so it's there without drawing the eye. The
	# track's margins are what gives the bar its width (and the list the room
	# beside it): an empty track with none is 0 pixels wide.
	var track := StyleBoxEmpty.new()
	track.content_margin_left = SCROLL_GAP + SCROLL_WIDTH / 2.0
	track.content_margin_right = SCROLL_WIDTH / 2.0
	bar.add_theme_stylebox_override("scroll", track)
	for state in [["grabber", FAINT], ["grabber_highlight", MUTED], ["grabber_pressed", ACCENT]]:
		var pill := box(state[1], Color(0, 0, 0, 0), RADIUS_PILL, 3)
		pill.expand_margin_left = -SCROLL_GAP
		bar.add_theme_stylebox_override(state[0], pill)
	return s


# ---------------------------------------------------------------- components
# Every clickable kind below has a style for each state: normal, hover
# (lighter, and a tile grows a little toward you), pressed, focus, disabled.
# Hover and press come from the one pointer, so they work the same with the
# mouse on a laptop and the controller ray in the headset.

## A text-only pill for small actions ("Clear the desk"); a soft fill on hover.
static func quiet_button(text: String) -> Button:
	var b := _button(text, Color(0, 0, 0, 0), SURFACE_HOVER, SURFACE_PRESSED, MUTED, Color(0, 0, 0, 0))
	b.add_theme_color_override("font_hover_color", TEXT)
	b.add_theme_color_override("font_pressed_color", TEXT)
	return b


## Brings a page in as it opens: it fades in and rises PAGE_SLIDE pixels into
## place over MOTION. With Reduce motion on it's simply there.
static func page_enter(c: Control) -> void:
	var seconds := motion()
	if seconds <= 0.0 or not c.is_inside_tree():
		return
	# A page can be shown again before it has finished coming in.
	var old = c.get_meta("enter_tween") if c.has_meta("enter_tween") else null
	if old is Tween and old.is_valid():
		old.custom_step(MOTION)
		old.kill()
	c.modulate.a = 0.0
	c.offset_top += PAGE_SLIDE
	c.offset_bottom += PAGE_SLIDE
	var t := c.create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(c, "modulate:a", 1.0, seconds)
	t.tween_property(c, "offset_top", c.offset_top - PAGE_SLIDE, seconds)
	t.tween_property(c, "offset_bottom", c.offset_bottom - PAGE_SLIDE, seconds)
	c.set_meta("enter_tween", t)


## Makes a tile grow slightly while it's pointed at (HOVER_SCALE), the way
## Quest menus lift what the ray is on. Nothing moves with Reduce motion on;
## the lighter hover color still shows.
## `trigger` is what the pointer is really over when it isn't `c` itself
## (the clear click layer on top of a card).
static func lift_on_hover(c: Control, trigger: Control = null) -> Control:
	var source := trigger if trigger else c
	c.resized.connect(func() -> void: c.pivot_offset = c.size / 2.0)
	source.mouse_entered.connect(func() -> void: _scale_to(c, HOVER_SCALE))
	source.mouse_exited.connect(func() -> void: _scale_to(c, 1.0))
	return c


static func _scale_to(c: Control, to: float) -> void:
	if not c.is_inside_tree():
		return
	var old = c.get_meta("hover_tween") if c.has_meta("hover_tween") else null
	if old is Tween and old.is_valid():
		old.kill()
	if reduce_motion or (c is BaseButton and c.disabled):
		c.scale = Vector2.ONE
		return
	var t := c.create_tween()
	t.tween_property(c, "scale", Vector2(to, to), MOTION_FAST).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	c.set_meta("hover_tween", t)


## A big clickable tile: an image on top, a title, a line of text, and a
## footer (an "Open" link, a progress line or tags). For modes, chapters and
## tasks. `image_height` 0 leaves the image out.
static func tile(tile_name: String, image_name: String, title: String, text: String, footer: Control, image_height := 300) -> Button:
	var card := Button.new()
	card.name = tile_name
	card.focus_mode = Control.FOCUS_NONE
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("normal", box(SURFACE, BORDER, RADIUS, 0))
	card.add_theme_stylebox_override("hover", box(SURFACE_HOVER, ACCENT, RADIUS, 0))
	card.add_theme_stylebox_override("pressed", box(SURFACE_PRESSED, ACCENT_PRESSED, RADIUS, 0))
	card.add_theme_stylebox_override("disabled", box(LOCKED_SURFACE, BORDER, RADIUS, 0))
	card.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var inside := VBoxContainer.new()
	inside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inside.offset_left = SPACE_MD
	inside.offset_top = SPACE_MD
	inside.offset_right = -SPACE_MD
	inside.offset_bottom = -SPACE_MD
	inside.add_theme_constant_override("separation", SPACE_SM)
	if image_height > 0:
		inside.add_child(image(image_name, Vector2(0, image_height)))
	var t := label(title, SIZE_HEADING - 8)
	inside.add_child(t)
	if text != "":
		inside.add_child(label(text, SIZE_SMALL, MUTED))
	var push_down := Control.new()
	push_down.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inside.add_child(push_down)
	if footer:
		inside.add_child(footer)
	pass_clicks_through(inside)
	card.add_child(inside)
	lift_on_hover(card)
	return card


## A small tile for something to spawn (Open World): a picture, its name and
## a tier tag ("Starter", "Mid", "High-end"; none when `tier` is ""). The
## whole tile is the button.
static func part_tile(tile_name: String, image_name: String, title: String, tier: String) -> Button:
	var card := Button.new()
	card.name = tile_name
	card.focus_mode = Control.FOCUS_NONE
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(0, WORLD_TILE_HEIGHT)
	card.add_theme_stylebox_override("normal", box(SURFACE, BORDER, RADIUS_SM, 0))
	card.add_theme_stylebox_override("hover", box(SURFACE_HOVER, ACCENT, RADIUS_SM, 0))
	card.add_theme_stylebox_override("pressed", box(SURFACE_PRESSED, ACCENT_PRESSED, RADIUS_SM, 0))
	card.add_theme_stylebox_override("disabled", box(LOCKED_SURFACE, BORDER, RADIUS_SM, 0))
	card.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var inside := VBoxContainer.new()
	inside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inside.offset_left = SPACE_SM
	inside.offset_top = SPACE_SM
	inside.offset_right = -SPACE_SM
	inside.offset_bottom = -SPACE_SM
	inside.add_theme_constant_override("separation", SPACE_XS)
	inside.add_child(image(image_name, Vector2(0, WORLD_TILE_IMAGE)))
	var t := label(title, SIZE_CAPTION + 2)
	t.max_lines_visible = 2
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	inside.add_child(t)
	var push_down := Control.new()
	push_down.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inside.add_child(push_down)
	if tier != "":
		var chip := tag(tier)
		chip.get_child(0).add_theme_font_size_override("font_size", SIZE_CAPTION)
		inside.add_child(chip)
	pass_clicks_through(inside)
	card.add_child(inside)
	lift_on_hover(card)
	return card


## A compact button for the small panels (the wrist menu, the desk tools):
## caption text, a short pill.
static func compact_button(text: String) -> Button:
	var b := secondary_button(text)
	b.custom_minimum_size = Vector2(0, WRIST_BUTTON_HEIGHT)
	b.add_theme_font_size_override("font_size", SIZE_CAPTION)
	b.clip_text = true
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := b.get_theme_stylebox(state).duplicate() as StyleBoxFlat
		style.content_margin_left = SPACE_SM
		style.content_margin_right = SPACE_SM
		style.content_margin_top = SPACE_XS
		style.content_margin_bottom = SPACE_XS
		b.add_theme_stylebox_override(state, style)
	return b


## A Label3D in the room in the menus' type: the name over a part, or (with
## `note`) the amber note that says why a part didn't fit.
static func room_label(note := false) -> Label3D:
	var l := Label3D.new()
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = WORLD_LABEL_SIZE
	l.outline_size = WORLD_LABEL_OUTLINE
	l.pixel_size = WORLD_LABEL_PIXEL
	l.modulate = WORLD_NOTE_COLOR if note else TEXT
	l.outline_modulate = GLASS_TINT
	l.width = 900
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.render_priority = 2
	l.outline_render_priority = 1
	return l


## A tile's action, e.g. "Open ›": accent text on a soft accent pill, so it
## reads as something you can press.
static func link(text: String) -> PanelContainer:
	return tag(text + "  ›", ACCENT_SOFT, ACCENT_HOVER)


## A see-through button laid over a card, so the whole card is one target:
## it takes the click and draws the hover and press states over the card.
static func click_layer(button_name: String) -> Button:
	var b := Button.new()
	b.name = button_name
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("hover", box(Color(1, 1, 1, 0.05), ACCENT, RADIUS, 0))
	b.add_theme_stylebox_override("pressed", box(Color(1, 1, 1, 0.09), ACCENT_PRESSED, RADIUS, 0))
	b.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return b


## One item of the nav rail. The selected one has a soft accent fill and
## white text; the others are quiet until pointed at.
static func nav_item(item_name: String, text: String, selected: bool) -> Button:
	var b := Button.new()
	b.name = item_name
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, BUTTON_HEIGHT_SMALL)
	b.add_theme_font_size_override("font_size", SIZE_SMALL + 2)
	var font := TEXT if selected else MUTED
	for state in ["font_color", "font_focus_color"]:
		b.add_theme_color_override(state, font)
	b.add_theme_color_override("font_hover_color", TEXT)
	b.add_theme_color_override("font_pressed_color", TEXT)
	b.add_theme_color_override("font_disabled_color", FAINT)
	var fill := ACCENT_SOFT if selected else Color(0, 0, 0, 0)
	var normal := box(fill, Color(0, 0, 0, 0), RADIUS_SM, SPACE_MD)
	if selected:
		# The accent bar on the left edge marks where you are.
		normal.border_color = ACCENT
		normal.border_width_left = 5
	b.add_theme_stylebox_override("normal", normal)
	var hover := box(SURFACE_HOVER if not selected else ACCENT_SOFT, Color(0, 0, 0, 0), RADIUS_SM, SPACE_MD)
	if selected:
		hover.border_color = ACCENT
		hover.border_width_left = 5
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", box(SURFACE_PRESSED, Color(0, 0, 0, 0), RADIUS_SM, SPACE_MD))
	b.add_theme_stylebox_override("disabled", box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), RADIUS_SM, SPACE_MD))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return b


## A row of pills to pick one option from, e.g. Standing / Seated. The chosen
## one is the main kind. Each pill is named "<prefix><value>" and calls
## on_pick(value).
static func choice(prefix: String, options: Array, chosen: String, on_pick: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", SPACE_SM)
	for option in options:
		var b: Button = selected_button(option[1]) if option[0] == chosen else secondary_button(option[1])
		b.name = prefix + str(option[0])
		b.custom_minimum_size = Vector2(240, BUTTON_HEIGHT_SMALL)
		b.add_theme_font_size_override("font_size", SIZE_SMALL + 2)
		b.pressed.connect(on_pick.bind(option[0]))
		row.add_child(b)
	return row


## A slim progress bar, 0 to 1, e.g. how much of a chapter is done.
static func progress(value: float, width := 0) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.value = clampf(value, 0.0, 1.0)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(width, 10)
	bar.add_theme_stylebox_override("background", box(BG, Color(0, 0, 0, 0), RADIUS_PILL, 0))
	bar.add_theme_stylebox_override("fill", box(ACCENT, Color(0, 0, 0, 0), RADIUS_PILL, 0))
	return bar


## The stars on a mission, a step or an act: three in a row, `count` of them lit,
## each `size` pixels tall. It stays that size whatever row or column it's in.
static func star_row(count: int, size := SIZE_SMALL) -> Control:
	return Stars.new(clampi(count, 0, 3), size)


## A five-pointed star's corners: `reach` to its points, and `waist` of that to
## the corners between them.
static func star_points(center: Vector2, reach: float, waist := 0.44) -> PackedVector2Array:
	return Stars.corners(center, reach, waist)


## The stars in star_row(), drawn: the font's own star is a color emoji on some
## computers.
class Stars extends Control:
	var _lit := 0
	var _star := 0.0

	func _init(lit: int, star: float) -> void:
		name = "Stars"
		set_meta("stars", lit)
		_lit = lit
		_star = star
		custom_minimum_size = Vector2(star * 3.0 + SPACE_XS * 2.0, star)
		size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	static func corners(center: Vector2, reach: float, waist := 0.44) -> PackedVector2Array:
		var points := PackedVector2Array()
		for i in 10:
			var angle := -PI / 2.0 + PI * i / 5.0
			points.append(center + Vector2(cos(angle), sin(angle)) * reach * (1.0 if i % 2 == 0 else waist))
		return points

	func _draw() -> void:
		# A five-pointed star is a little wider than it is tall: this reach makes
		# it exactly as wide as its box, and sits it in the middle.
		var reach := _star / (2.0 * sin(TAU / 5.0))
		var drop := (_star + reach * (1.0 - cos(TAU / 10.0))) / 2.0
		for k in 3:
			var points := corners(Vector2((_star + SPACE_XS) * k + _star / 2.0, drop), reach)
			var color := ACCENT if k < _lit else FAINT
			draw_colored_polygon(points, color)
			# The fill's edge is jagged on its own; a thin line smooths it.
			points.append(points[0])
			draw_polyline(points, color, 1.0, true)


## Children of a card pass clicks through to the card under them.
static func pass_clicks_through(node: Node) -> void:
	if node is Control:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		pass_clicks_through(child)


## The kinds of buttons the helpers make, for the tests: each must have a
## style for every state.
const BUTTON_STATES := ["normal", "hover", "pressed", "focus", "disabled"]
