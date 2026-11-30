extends RefCounted
## The menus' look (Phase 6, docs/MENU_STYLE.md): dark frosted-glass panels
## floating in the room, white and soft-gray text, one calm azure accent, pill
## buttons and big image tiles. Every color, size, corner, spacing, glass and
## motion value lives here; pages and panels build their controls through
## these helpers, so the style lives in one place.

# ---------------------------------------------------------------- color

## The glass: a dark tint the room shows faintly through, a fine frosted
## grain, and a thin light rim (scripts/ui/menu_screen_3d.gd draws it).
const GLASS_TINT := Color("#161C28")
const GLASS_ALPHA := 0.82
const GLASS_GRAIN := 0.04
const RIM := Color(1, 1, 1, 0.16)

## The panel as it looks when solid (and what text sits on): the glass with
## the room fully hidden.
const PANEL := Color("#1A2130")
## Raised surfaces on the glass: cards, tiles, normal buttons.
const CARD := Color("#232B3B")
const CARD_HOVER := Color("#2C3647")
const CARD_PRESSED := Color("#364154")
## A step or tile that can't be used yet.
const LOCKED := Color("#1E2533")
## Thin edges: card borders, the rail's divider.
const BORDER := Color(1, 1, 1, 0.10)
## The screen behind the panels inside a scroll bar's track.
const BG := Color(1, 1, 1, 0.04)

const TEXT := Color("#F3F5F8")
## Secondary text: descriptions, captions.
const MUTED := Color("#A9B1BF")
## Decoration only (numbers on locked steps), never text you must read.
const FAINT := Color("#6E7787")

## The one accent: what's selected, what's next, what's pointed at.
const ACCENT := Color("#7FB2FF")
const ACCENT_HOVER := Color("#9AC3FF")
const ACCENT_PRESSED := Color("#6399EA")
## The accent as a soft fill (a selected rail item, the next roadmap step).
const ACCENT_SOFT := Color(0.498, 0.698, 1.0, 0.16)

## The main button on a screen: a light pill with dark text.
const PRIMARY := Color("#F3F5F8")
const PRIMARY_HOVER := Color("#FFFFFF")
const PRIMARY_PRESSED := Color("#DCE1E8")
const ON_PRIMARY := Color("#121722")

## Done, and only done.
const DONE := Color("#6FD39A")
const DONE_SOFT := Color(0.435, 0.827, 0.604, 0.16)

## The menu room behind the panels: a deep navy lobby, lighter overhead, a
## soft floor and a faint accent ring.
const ROOM_BG := Color("#0E1420")
const ROOM_SKY := Color("#2A3A55")
const ROOM_FLOOR := Color("#1F2838")
const ROOM_RING := Color(0.498, 0.698, 1.0, 0.35)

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

# ---------------------------------------------------------------- motion

const MOTION_FAST := 0.12
const MOTION := 0.18
## How much a pointed-at button or tile grows, and how far a page slides in.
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
	return _button(text, CARD, CARD_HOVER, CARD_PRESSED, TEXT, BORDER)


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
	b.add_theme_stylebox_override("disabled", box(LOCKED, Color(0, 0, 0, 0), RADIUS_PILL, SPACE_LG))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	return b


## A menu image by name (e.g. "mode_free_play"), sized `size` pixels. Shows
## res://ui/images/<name>.png when it exists, otherwise a placeholder with the
## image's name, so it's clear which image goes there.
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
		t.texture = load(path)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		frame.add_child(t)
		return frame
	var p := PanelContainer.new()
	p.name = "Placeholder_" + name
	p.custom_minimum_size = size
	p.add_theme_stylebox_override("panel", box(LOCKED, BORDER, RADIUS - 6, SPACE_SM))
	# Small placeholders get smaller text, so the image's name fits.
	var l := label("image: " + name, SIZE_SMALL if size.x == 0 or size.x >= 400 else SIZE_CAPTION, FAINT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


## A small rounded tag, e.g. a topic or "Done". It stays the size of its
## text: a row or column it sits in can't stretch it into a wide or tall blob.
static func tag(text: String, fill := CARD_HOVER, font := MUTED) -> PanelContainer:
	var p := PanelContainer.new()
	var pill := box(fill, Color(0, 0, 0, 0), RADIUS_PILL, 0)
	pill.content_margin_left = SPACE_MD
	pill.content_margin_right = SPACE_MD
	pill.content_margin_top = 6
	pill.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", pill)
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := label(text, SIZE_CAPTION, font)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


## A vertical scroll area with a slim, quiet scrollbar.
static func scroll() -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var bar := s.get_v_scroll_bar()
	bar.add_theme_stylebox_override("scroll", box(BG, Color(0, 0, 0, 0), RADIUS_PILL, 6))
	bar.add_theme_stylebox_override("grabber", box(CARD_HOVER, Color(0, 0, 0, 0), RADIUS_PILL, 6))
	bar.add_theme_stylebox_override("grabber_highlight", box(MUTED, Color(0, 0, 0, 0), RADIUS_PILL, 6))
	bar.add_theme_stylebox_override("grabber_pressed", box(ACCENT, Color(0, 0, 0, 0), RADIUS_PILL, 6))
	return s


# ---------------------------------------------------------------- components
# Every clickable kind below has a style for each state: normal, hover
# (lighter, and it grows a little toward you), pressed, focus and disabled.
# Hover and press come from the one pointer, so they work the same with the
# mouse on a laptop and the controller ray in the headset.

## A text-only pill for small actions ("Clear the desk"); a soft fill on hover.
static func quiet_button(text: String) -> Button:
	var b := _button(text, Color(0, 0, 0, 0), CARD, CARD_PRESSED, MUTED, Color(0, 0, 0, 0))
	b.add_theme_color_override("font_hover_color", TEXT)
	b.add_theme_color_override("font_pressed_color", TEXT)
	return b


## Makes a control grow slightly while it's pointed at (HOVER_SCALE), the way
## Quest menus lift what the ray is on. Nothing moves with Reduce motion on;
## the lighter hover color still shows.
static func lift_on_hover(c: Control) -> Control:
	c.resized.connect(func() -> void: c.pivot_offset = c.size / 2.0)
	c.mouse_entered.connect(func() -> void: _scale_to(c, HOVER_SCALE))
	c.mouse_exited.connect(func() -> void: _scale_to(c, 1.0))
	return c


static func _scale_to(c: Control, to: float) -> void:
	if not c.is_inside_tree():
		return
	var old = c.get_meta("hover_tween", null)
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
	card.add_theme_stylebox_override("normal", box(CARD, BORDER, RADIUS, 0))
	card.add_theme_stylebox_override("hover", box(CARD_HOVER, ACCENT, RADIUS, 0))
	card.add_theme_stylebox_override("pressed", box(CARD_PRESSED, ACCENT_PRESSED, RADIUS, 0))
	card.add_theme_stylebox_override("disabled", box(LOCKED, BORDER, RADIUS, 0))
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


## An accent link line for a tile's footer, e.g. "Open  >".
static func link(text: String) -> Label:
	var l := label(text + "  >", SIZE_BODY - 2, ACCENT)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l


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
	var normal := box(fill, Color(0, 0, 0, 0), RADIUS_PILL, SPACE_MD)
	if selected:
		# The accent bar on the left edge marks where you are.
		normal.border_color = ACCENT
		normal.border_width_left = 6
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", box(CARD if not selected else ACCENT_SOFT, Color(0, 0, 0, 0), RADIUS_PILL, SPACE_MD))
	b.add_theme_stylebox_override("pressed", box(CARD_PRESSED, Color(0, 0, 0, 0), RADIUS_PILL, SPACE_MD))
	b.add_theme_stylebox_override("disabled", box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), RADIUS_PILL, SPACE_MD))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return b


## A row of pills to pick one option from, e.g. Standing / Seated. The chosen
## one is the main kind. Each pill is named "<prefix><value>" and calls
## on_pick(value).
static func choice(prefix: String, options: Array, chosen: String, on_pick: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", SPACE_SM)
	for option in options:
		var b: Button = primary_button(option[1]) if option[0] == chosen else secondary_button(option[1])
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


## Children of a card pass clicks through to the card under them.
static func pass_clicks_through(node: Node) -> void:
	if node is Control:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		pass_clicks_through(child)


## The kinds of buttons the helpers make, for the tests: each must have a
## style for every state.
const BUTTON_STATES := ["normal", "hover", "pressed", "focus", "disabled"]
