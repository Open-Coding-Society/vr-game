extends Control
## Draws everything that is printed or written in the lab (posters, the
## whiteboard, the tool board, labels) as one picture, for
## tools/make_lab_extras.gd. The words come from data/lab.json; the colors are
## the menus' (scripts/ui/menu_theme.gd), printed on light paper so a poster
## can't be taken for a panel you can press.

const MenuTheme := preload("res://scripts/ui/menu_theme.gd")

const SIZE := Vector2i(2048, 2048)
## Where each print is in the picture (pixels).
const REGIONS := {
	"strip_a": Rect2(8, 8, 2028, 156), "strip_b": Rect2(8, 172, 2028, 156),
	"cables": Rect2(8, 336, 1216, 748), "tools": Rect2(1232, 336, 808, 524),
	"screen_0": Rect2(1232, 868, 400, 225), "screen_1": Rect2(1640, 868, 400, 225),
	"whiteboard": Rect2(8, 1100, 1080, 600),
	"safety": Rect2(1096, 1100, 456, 608), "bits": Rect2(1560, 1100, 456, 608),
	"exit": Rect2(8, 1826, 240, 110), "box": Rect2(860, 1826, 300, 200), "ewaste": Rect2(1180, 1826, 420, 200),
}
const PLATE := Rect2(8, 1716, 320, 50)
const PLATE_STEP := 328.0
const TAG := Rect2(8, 1774, 240, 44)
const TAG_STEP := 248.0
## Flat colors for the simple shapes: a small square each.
const SWATCHES := {
	"white": Color("#E4E5E3"), "metal": Color("#A9AFB8"), "dark": Color("#20242C"), "navy": MenuTheme.PANEL,
	"blue_cable": Color("#3F74B8"), "grey_cable": Color("#8C929C"), "azure": MenuTheme.ACCENT, "green": MenuTheme.DONE,
	"bin": Color("#5B6F92"), "lid": Color("#465878"), "red": Color("#C4504C"), "led": Color("#8BF0B4"), "tape": Color("#C9B391"), "bin_green": Color("#2E7D55"), "bin_rim": Color("#235F41"),
	"marker_navy": Color("#22335C"), "marker_green": Color("#2F8A57"), "amber": Color("#F2B544"), "paper": MenuTheme.PRIMARY,
}
const SWATCH := Rect2(300, 1840, 24, 24)

## Printing colors: the theme's dark on light pair, and its accents deep
## enough to read on paper.
const PAPER := MenuTheme.PRIMARY
const INK := MenuTheme.ON_PRIMARY
const SOFT_INK := Color("#4A5468")
const BLUE := Color("#2F62AE")
const GOLD := Color("#E3B23C")
const WARN := Color("#B23A34")

## The board's tools as flat triangles in the board's own meters:
## {id: PackedVector2Array}, set by the tool before drawing.
var silhouettes := {}
var data := {}
var _font: Font
var _bold: FontVariation


static func region(id: String) -> Rect2:
	return REGIONS[id]


static func plate(i: int) -> Rect2:
	return Rect2(PLATE.position + Vector2(PLATE_STEP * i, 0), PLATE.size)


static func tag(i: int) -> Rect2:
	return Rect2(TAG.position + Vector2(TAG_STEP * i, 0), TAG.size)


static func swatch(id: String) -> Vector2:
	var i: int = SWATCHES.keys().find(id)
	return SWATCH.position + Vector2(i * 32.0, 0) + SWATCH.size / 2.0


func _draw() -> void:
	_font = ThemeDB.fallback_font
	_bold = FontVariation.new()
	_bold.base_font = _font
	_bold.variation_embolden = 0.7
	draw_rect(Rect2(Vector2.ZERO, SIZE), SWATCHES.white)
	_strip()
	_cables(REGIONS.cables)
	_tools(REGIONS.tools)
	_whiteboard(REGIONS.whiteboard)
	_safety(REGIONS.safety)
	_bits(REGIONS.bits)
	for i in data.screens.size():
		_screen(REGIONS["screen_%d" % i], data.screens[i])
	for i in data.shelf.size():
		_label(plate(i), data.shelf[i].plate, MenuTheme.PANEL, MenuTheme.TEXT, true)
	var tags: Array = data.bins + data.tags
	for i in tags.size():
		_label(tag(i), tags[i], PAPER, INK, true)
	_exit(REGIONS.exit)
	_box_label(REGIONS.box)
	_ewaste(REGIONS.ewaste)
	draw_rect(Rect2(292, 1832, 32 * SWATCHES.size() + 16, 40), SWATCHES.dark)
	for id in SWATCHES:
		draw_rect(Rect2(swatch(id) - Vector2(16, 20), Vector2(32, 40)), SWATCHES[id])


# --- Helpers --------------------------------------------------------------------
## Text with its capitals starting `y` pixels down and `caps` pixels tall.
func _text(at: Vector2, words: String, caps: float, color: Color, bold := false, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	var size := _size(caps)
	draw_string(_bold if bold else _font, at + Vector2(0, caps), words, align, width, size, color)


## The font size whose capitals are this tall.
static func _size(caps: float) -> int:
	return roundi(caps / 0.714)


func _wide(words: String, caps: float, bold := false) -> float:
	return (_bold if bold else _font).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, _size(caps)).x


## Words broken into lines that fit; returns how far down they end.
func _wrapped(at: Vector2, words: String, caps: float, width: float, color: Color, bold := false, centered := false, gap := 1.75) -> float:
	var line := ""
	var y := at.y
	for word in words.split(" ") + PackedStringArray([""]):
		var longer := (line + " " + word).strip_edges()
		if word == "" or _wide(longer, caps, bold) > width:
			_text(Vector2(at.x + ((width - _wide(line, caps, bold)) / 2.0 if centered else 0.0), y), line, caps, color, bold)
			y += caps * gap
			line = word
		else:
			line = longer
	return y


func _round(rect: Rect2, color: Color, radius := 10, border := Color.TRANSPARENT, border_width := 0) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.corner_detail = 12
	box.border_color = border
	box.set_border_width_all(border_width)
	box.anti_aliasing = true
	draw_style_box(box, rect)


func _label(rect: Rect2, words: String, fill: Color, ink: Color, bold: bool) -> void:
	draw_rect(rect, fill)
	var caps := _fitting(words, rect.size.y * 0.46, rect.size.x - 20, bold)
	_text(rect.position + Vector2((rect.size.x - _wide(words, caps, bold)) / 2.0, (rect.size.y - caps) / 2.0), words, caps, ink, bold)


## A poster's paper and its title band; returns the band's bottom.
func _poster(rect: Rect2, title: String, caps: float, band: float) -> float:
	draw_rect(rect, PAPER)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x, band)), MenuTheme.PANEL)
	draw_rect(Rect2(rect.position + Vector2(0, band), Vector2(rect.size.x, 6)), MenuTheme.ACCENT)
	_text(rect.position + Vector2(28, (band - caps) / 2.0), title, caps, MenuTheme.TEXT, true)
	return rect.position.y + band + 6


# --- Letters in binary ----------------------------------------------------------
## The alphabet over the whiteboard, each letter with its byte: two rows here,
## one long strip on the wall. It's the key to the whiteboard's corner.
func _strip() -> void:
	for row in 2:
		var rect: Rect2 = REGIONS["strip_a" if row == 0 else "strip_b"]
		draw_rect(rect, MenuTheme.PANEL)
		var step := rect.size.x / 13.0
		for i in 13:
			var code := "A".unicode_at(0) + row * 13 + i
			var x := rect.position.x + i * step
			if i % 2 == 1:
				draw_rect(Rect2(x, rect.position.y, step, rect.size.y), Color("#232C3F"))
			_text(Vector2(x, rect.position.y + 20), char(code), 56, MenuTheme.TEXT, true, HORIZONTAL_ALIGNMENT_CENTER, step)
			var byte := byte_of(code).insert(4, " ")
			_text(Vector2(x + (step - _wide(byte, 21.5, true)) / 2.0, rect.position.y + 102), byte, 21.5, MenuTheme.ACCENT, true)


static func byte_of(code: int) -> String:
	var out := ""
	for i in range(7, -1, -1):
		out += "1" if code & (1 << i) else "0"
	return out


# --- Cables ---------------------------------------------------------------------
func _cables(rect: Rect2) -> void:
	var top := _poster(rect, data.cables.title, 46, 104)
	var pad := 28.0
	var step := (rect.size.x - pad * 2) / 4.0
	for i in 4:
		var cell: Dictionary = data.cables.cells[i]
		var x := rect.position.x + pad + i * step
		var w := step - 16
		_text(Vector2(x, top + 28), cell.name, 32, INK, true)
		_text(Vector2(x, top + 82), cell.view, _fitting(cell.view, 15, w), SOFT_INK)
		var box := Rect2(x, top + 122, w, 330)
		_round(box, Color("#DDE4EF"), 14)
		# The drawings are laid out in a box 270 tall.
		draw_set_transform(box.get_center() - Vector2(box.get_center().x, box.position.y + 135) * 1.12, 0, Vector2.ONE * 1.12)
		match cell.id:
			"ethernet": _rj45(box)
			"usb": _usb(box)
			"hdmi": _hdmi(box)
			"power": _c13(box)
		draw_set_transform(Vector2.ZERO)
		_wrapped(Vector2(x, top + 480), cell.text, 19, w, INK, false, false, 1.85)


## The capitals' height at which these words fit the width, at most `caps`.
func _fitting(words: String, caps: float, width: float, bold := false) -> float:
	while _wide(words, caps, bold) > width:
		caps -= 0.5
	return caps


const WIRES := [["#F08A24", true], ["#F08A24", false], ["#3C9A4E", true], ["#2F62AE", false], ["#2F62AE", true], ["#3C9A4E", false],
	["#7A4B2A", true], ["#7A4B2A", false]]


## An Ethernet plug held with the clip at the back and the contacts up: T568B,
## pin 1 (orange and white) on the left.
func _rj45(box: Rect2) -> void:
	var w := 176.0
	var x := box.position.x + (box.size.x - w) / 2.0
	var y := box.position.y + 40
	_round(Rect2(x, y, w, 158), Color("#F8FBFF"), 8, SOFT_INK, 3)
	_round(Rect2(x + 22, y + 158, w - 44, 60), Color("#3F74B8"), 6)
	var step := (w - 24) / 8.0
	for i in 8:
		var at := x + 12 + step * i
		_text(Vector2(at, y - 26), str(i + 1), 15, INK, true, HORIZONTAL_ALIGNMENT_CENTER, step)
		draw_rect(Rect2(at + 4, y + 6, step - 8, 34), GOLD)
		var color := Color(WIRES[i][0])
		var wire := Rect2(at + 3, y + 44, step - 6, 111)
		draw_rect(wire, color)
		if WIRES[i][1]:  # the white wire of the pair, with a stripe
			draw_rect(wire.grow_individual(-1.5, 0, -1.5, 0), Color.WHITE)
			for k in 4:
				draw_rect(Rect2(wire.position + Vector2(0, 6 + k * 28), Vector2(wire.size.x, 13)), color)


## A USB-A port: the tongue is at the top, pin 1 (5 V) on the left.
func _usb(box: Rect2) -> void:
	var w := 236.0
	var x := box.position.x + (box.size.x - w) / 2.0
	var y := box.position.y + 62
	_round(Rect2(x, y, w, 102), Color("#F8FBFF"), 10, SOFT_INK, 7)
	draw_rect(Rect2(x + 18, y + 18, w - 36, 34), Color("#33405C"))
	var names := ["5 V", "D-", "D+", "GND"]
	# The two power pins are longer than the data pins on a plug, and all four
	# are spaced 2.5, 2, 2.5 mm.
	var places := [-0.5, -0.143, 0.143, 0.5]
	for i in 4:
		var at: float = x + w / 2.0 + places[i] * 156.0
		draw_rect(Rect2(at - 15, y + 46, 30, 15), GOLD)
		_text(Vector2(at - 40, y - 30), str(i + 1), 17, INK, true, HORIZONTAL_ALIGNMENT_CENTER, 80)
		_text(Vector2(at - 40, y + 120), names[i], 15, INK, true, HORIZONTAL_ALIGNMENT_CENTER, 80)


## An HDMI port, wide side up: 19 to 1 along the top, 18 to 2 below.
func _hdmi(box: Rect2) -> void:
	var c := box.position + Vector2(box.size.x / 2.0, 126)
	var shape := PackedVector2Array([Vector2(-122, -52), Vector2(122, -52), Vector2(122, 14), Vector2(88, 52), Vector2(-88, 52), Vector2(-122, 14)])
	var placed := PackedVector2Array()
	for p in shape:
		placed.append(c + p)
	draw_colored_polygon(placed, Color("#F8FBFF"))
	placed.append(placed[0])
	draw_polyline(placed, SOFT_INK, 7, true)
	draw_rect(Rect2(c + Vector2(-108, -12), Vector2(216, 18)), Color("#33405C"))
	for i in 10:
		var x := c.x - 99 + i * 22.0
		draw_rect(Rect2(x - 5.5, c.y - 17, 11, 9), GOLD)
		if i in [0, 9]:
			_text(Vector2(x - 20, c.y - 84), str(19 - i * 2), 15, INK, true, HORIZONTAL_ALIGNMENT_CENTER, 40)
		if i < 9:
			draw_rect(Rect2(x + 5.5, c.y + 2, 11, 9), GOLD)
			if i in [0, 8]:
				_text(Vector2(x - 9, c.y + 66), str(18 - i * 2), 15, INK, true, HORIZONTAL_ALIGNMENT_CENTER, 40)


## The power cord's end (C13): ground on its own, the two that carry the power
## side by side.
func _c13(box: Rect2) -> void:
	var c := box.position + Vector2(box.size.x / 2.0, 142)
	var shape := PackedVector2Array([Vector2(-56, -72), Vector2(56, -72), Vector2(100, -30), Vector2(100, 66), Vector2(-100, 66), Vector2(-100, -30)])
	var placed := PackedVector2Array()
	for p in shape:
		placed.append(c + p)
	draw_colored_polygon(placed, Color("#33405C"))
	for at in [Vector2(0, -28), Vector2(-54, 18), Vector2(54, 18)]:
		draw_rect(Rect2(c + at - Vector2(9, 22), Vector2(18, 44)), Color("#0B0F18"))
	_text(Vector2(box.position.x, box.position.y + 34), "Ground", 17, Color("#2F7D4A"), true, HORIZONTAL_ALIGNMENT_CENTER, box.size.x)
	_text(Vector2(box.position.x, c.y + 80), "Power", 17, INK, true, HORIZONTAL_ALIGNMENT_CENTER, box.size.x)


# --- Tools ----------------------------------------------------------------------
## The tool board: painted navy with its peg holes, a light shape where each
## tool hangs, and what each one is for in the middle.
func _tools(rect: Rect2) -> void:
	draw_rect(rect, Color("#2A3242"))
	var scale := rect.size.x / 1.35
	# The peg holes, a grid of 25.4 mm from the board's own middle.
	for ix in range(-26, 27):
		for iy in range(5, 40):
			var p := Vector2(ix, iy) * 0.0254
			if p.y > 0.135 and p.y < 0.99:
				draw_circle(_on_board(rect, p), 0.0032 * scale, Color("#1B212E"), true, -1.0, true)
	for id in silhouettes:
		var shape: PackedVector2Array = silhouettes[id]
		for i in range(0, shape.size(), 3):
			var corners := PackedVector2Array([_on_board(rect, shape[i]), _on_board(rect, shape[i + 1]), _on_board(rect, shape[i + 2])])
			for k in 3:
				draw_line(corners[k], corners[(k + 1) % 3], Color("#8FA6CC"), 0.016 * scale)
				draw_circle(corners[k], 0.008 * scale, Color("#8FA6CC"))
	for id in silhouettes:
		var shape: PackedVector2Array = silhouettes[id]
		for i in range(0, shape.size(), 3):
			var corners := PackedVector2Array([_on_board(rect, shape[i]), _on_board(rect, shape[i + 1]), _on_board(rect, shape[i + 2])])
			draw_primitive(corners, PackedColorArray([Color("#4C5D80")]), PackedVector2Array())
			for k in 3:
				draw_line(corners[k], corners[(k + 1) % 3], Color("#4C5D80"), 1.5)
	var top := rect.position + Vector2(0, 0.055 * scale)
	_text(top, data.board.title, 0.038 * scale, MenuTheme.TEXT, true, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)
	_text(top + Vector2(0, 0.062 * scale), data.board.line, 0.021 * scale, Color("#C9D3E4"), false, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)
	for i in data.tools.size():
		var tool: Dictionary = data.tools[i]
		var left: bool = i < 5
		# The label's own height on the board, and a line to its tool.
		var at := _on_board(rect, Vector2(-0.30 if left else 0.30, tool.label_y))
		var align := HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_RIGHT
		var x := at.x if left else at.x - 0.30 * scale
		_text(Vector2(x, at.y - 0.032 * scale), tool.name, 0.024 * scale, MenuTheme.TEXT, true, align, 0.30 * scale)
		_text(Vector2(x, at.y + 0.007 * scale), tool.use, 0.0175 * scale, Color("#C9D3E4"), false, align, 0.32 * scale if left else 0.30 * scale)
		var shape: PackedVector2Array = silhouettes[tool.id]
		var box := Rect2(shape[0], Vector2.ZERO)
		for p in shape:
			box = box.expand(p)
		var edge := Vector2(box.end.x + 0.012 if left else box.position.x - 0.012, box.get_center().y)
		draw_polyline(PackedVector2Array([_on_board(rect, edge), at + Vector2(-0.012 * scale if left else 0.012 * scale, -0.018 * scale)]), Color("#8FA6CC"), 1.8, true)


## The board's own meters (its middle at the bottom of the uprights) to pixels.
static func _on_board(rect: Rect2, p: Vector2) -> Vector2:
	var scale := rect.size.x / 1.35
	return rect.position + Vector2(p.x + 0.675, 1.0 - p.y) * scale


# --- The other posters ------------------------------------------------------------
func _safety(rect: Rect2) -> void:
	var y := _poster(rect, data.safety.title, 25, 76) + 26
	for i in data.safety.steps.size():
		draw_circle(rect.position + Vector2(46, y - rect.position.y + 12), 21, BLUE, true, -1.0, true)
		_text(Vector2(rect.position.x + 25, y + 2), str(i + 1), 19, Color.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER, 42)
		y = maxf(_wrapped(Vector2(rect.position.x + 84, y + 3), data.safety.steps[i], 16.5, rect.size.x - 104, INK), y + 30) + 25
	var box := Rect2(rect.position.x + 18, rect.end.y - 128, rect.size.x - 36, 110)
	_round(box, WARN, 12)
	_wrapped(box.position + Vector2(20, 18), data.safety.never, 16.5, box.size.x - 36, Color.WHITE, true)


## 1 to 8 bits, and as many squares as they can count: each row is twice the
## one above.
func _bits(rect: Rect2) -> void:
	var y := _poster(rect, data.bits.title, 25, 76) + 20
	var cell := 7.6
	for n in range(1, 9):
		var count := 1 << n
		var rows := ceili(count / 32.0)
		_text(Vector2(rect.position.x + 24, y), "%d bit%s" % [n, "" if n == 1 else "s"], 17, INK, true)
		_text(Vector2(rect.position.x + 112, y), str(count), 17, BLUE, true, HORIZONTAL_ALIGNMENT_RIGHT, 58)
		var x := rect.position.x + 186
		for i in count:
			draw_rect(Rect2(x + (i % 32) * cell, y + (i / 32) * (cell + 0.6), cell - 1.8, cell - 1.2), BLUE)
		y += maxf(rows * (cell + 0.6), 19) + 22
	_wrapped(Vector2(rect.position.x + 24, rect.end.y - 74), data.bits.footer, 17, rect.size.x - 48, INK, true)


func _screen(rect: Rect2, screen: Dictionary) -> void:
	draw_rect(rect, MenuTheme.ROOM_BG)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x, 6)), MenuTheme.ACCENT)
	_text(rect.position + Vector2(0, 52), screen.name, 36, MenuTheme.TEXT, true, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)
	_text(rect.position + Vector2(0, 112), screen.address, 24, MenuTheme.ACCENT, true, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)
	var w := _wide(screen.line, 18, true) + 48
	_round(Rect2(rect.position.x + (rect.size.x - w) / 2.0, rect.position.y + 160, w, 42), Color("#24433A"), 21)
	_text(rect.position + Vector2(0, 172), screen.line, 18, MenuTheme.DONE, true, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)


func _exit(rect: Rect2) -> void:
	draw_rect(rect, Color("#1E7A47"))
	_text(rect.position + Vector2(0, 27), data.exit, 56, Color.WHITE, true, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)


func _box_label(rect: Rect2) -> void:
	draw_rect(rect, PAPER)
	draw_rect(rect.grow(-6), INK, false, 3)
	_text(rect.position + Vector2(20, 24), data.box.title, _fitting(data.box.title, 26, rect.size.x - 40, true), INK, true)
	_text(rect.position + Vector2(20, 72), data.box.line, _fitting(data.box.line, 20, rect.size.x - 40), INK)
	# This way up.
	for i in 2:
		var x := rect.position.x + 200 + i * 40
		var y := rect.position.y + 112
		draw_colored_polygon(PackedVector2Array([Vector2(x, y), Vector2(x + 15, y + 26), Vector2(x - 15, y + 26)]), INK)
		draw_rect(Rect2(x - 5, y + 25, 10, 34), INK)
	draw_rect(Rect2(rect.position.x + 172, rect.position.y + 176, 96, 5), INK)
	var bars := RandomNumberGenerator.new()
	bars.seed = 128
	var at := 20.0
	while at < 145.0:
		var wide := bars.randi_range(1, 3) * 2.0
		draw_rect(Rect2(rect.position + Vector2(at, 112), Vector2(wide, 68)), INK)
		at += wide + bars.randi_range(1, 3) * 2.0


func _ewaste(rect: Rect2) -> void:
	draw_rect(rect, Color("#1E7A47"))
	_text(rect.position + Vector2(22, 24), data.ewaste.title, 40, Color.WHITE, true)
	_wrapped(rect.position + Vector2(22, 92), data.ewaste.text, 19, rect.size.x - 36, Color.WHITE, true)


# --- The whiteboard -------------------------------------------------------------
## Marker capitals as strokes on a grid 4 wide and 6 tall (y up), so the board
## is written by hand and not typeset.
const HAND := {
	"A": ["0,0 2,6 4,0", "0.8,2.2 3.3,2.2"], "B": ["0,0 0,6 2.6,6 3.4,5 2.6,3.3 0,3.2", "2.4,3.3 3.8,2 3,0 0,0"],
	"C": ["3.8,5 2.4,6 0.8,5.2 0,3 0.8,0.8 2.4,0 3.8,1"], "D": ["0,0 0,6 2,5.8 3.8,4 3.8,2 2,0.1 0,0"], "E": ["3.6,6 0,6 0,0 3.7,0", "0,3.1 2.9,3.1"],
	"F": ["3.6,6 0,6 0,0", "0,3.1 2.9,3.1"], "G": ["3.8,5 2.4,6 0.8,5.2 0,3 0.8,0.8 2.4,0 3.8,1 3.8,2.7 2.3,2.7"], "H": ["0,0 0,6", "3.8,0 3.8,6", "0,3 3.8,3.1"],
	"I": ["1.5,0 1.5,6"], "J": ["3,6 3,1.4 2,0 0.7,0.3 0,1.6"], "K": ["0,0 0,6", "3.6,6 0,2.6", "1.2,3.6 3.8,0"], "L": ["0,6 0,0 3.4,0"],
	"M": ["0,0 0.3,6 2.2,2 4.1,6 4.4,0"], "N": ["0,0 0,6 3.8,0 3.8,6"], "O": ["2,6 0.5,5 0,3 0.6,0.9 2,0 3.5,0.9 4,3 3.4,5 2,6"],
	"P": ["0,0 0,6 2.6,6 3.7,4.8 2.7,3 0,2.9"], "Q": ["2,6 0.5,5 0,3 0.6,0.9 2,0 3.5,0.9 4,3 3.4,5 2,6", "2.6,1.6 4.2,-0.4"], "R": ["0,0 0,6 2.6,6 3.6,4.8 2.7,3.2 0,3", "1.8,3 3.8,0"],
	"S": ["3.6,5.2 2.2,6 0.6,5.4 0.5,4 3.2,2.6 3.7,1.2 2.2,0 0.3,0.7"], "T": ["0,6 4,6", "2,6 2,0"], "U": ["0,6 0.1,1.6 1.8,0 3.6,1.4 3.8,6"], "V": ["0,6 2,0 4,6"],
	"W": ["0,6 1.1,0 2.4,4.4 3.6,0 4.8,6"], "X": ["0,0 3.8,6", "0,6 3.8,0"], "Y": ["0,6 2,3 4,6", "2,3 2,0"], "Z": ["0,6 3.8,6 0,0 3.8,0"],
	"0": ["2,6 0.5,5 0,3 0.6,0.9 2,0 3.3,0.9 3.7,3 3.2,5 2,6"], "1": ["0.8,4.8 2,6 2,0"], "2": ["0.2,4.8 1.6,6 3.2,5.2 3,3.6 0,0 3.7,0"],
	"3": ["0.3,5.4 2,6 3.3,4.8 1.6,3.2 3.6,1.8 2.4,0 0.2,0.6"], "4": ["2.8,0 2.8,6 0,2 3.9,2"], "5": ["3.4,6 0.6,6 0.4,3.5 2.4,3.7 3.6,2 2.4,0 0.3,0.5"],
	"6": ["3,6 0.8,3.6 0.2,1.6 1.6,0 3.4,1 3,2.9 0.6,2.6"], "7": ["0,6 3.7,6 1.4,0"], "8": ["1.9,3.2 0.5,4.6 1.9,6 3.3,4.6 1.9,3.2 0.2,1.5 1.9,0 3.6,1.5 1.9,3.2"],
	"9": ["3.3,4 1.6,3 0.3,4.5 1.6,6 3.3,5 3.2,2 2.4,0"], ".": ["0.6,0 0.9,0.3"], "'": ["0.8,6 0.6,4.8"], "?": ["0.2,4.9 1.6,6 3.2,5 2.8,3.6 1.7,2.7 1.7,1.7", "1.7,0 1.8,0.3"],
	"-": ["0.4,3 2.8,3.1"], ",": ["0.8,0.4 0.5,-0.9"], ":": ["0.8,3.6 0.9,3.8", "0.8,0.6 0.9,0.8"],
}
const NAVY_MARKER := Color("#22335C")
const GREEN_MARKER := Color("#2F8A57")
const BLUE_MARKER := Color("#2F6CC0")
const RED_MARKER := Color("#C23B38")

var _shaky := RandomNumberGenerator.new()


func _hand_width(words: String, caps: float) -> float:
	var x := 0.0
	for letter in words:
		x += _advance(letter) * caps / 6.0
	return x


static func _advance(letter: String) -> float:
	return {" ": 3.2, "I": 3.2, ".": 2.2, "'": 2.0, ",": 2.2, ":": 2.2, "M": 5.9, "W": 6.2, "1": 4.2}.get(letter, 5.4)


func _hand(at: Vector2, words: String, caps: float, color: Color, centered := false) -> void:
	var unit := caps / 6.0
	var x := at.x - (_hand_width(words, caps) / 2.0 if centered else 0.0)
	for letter in words:
		var lift := _shaky.randf_range(-0.35, 0.35)
		var lean := _shaky.randf_range(0.02, 0.10)
		for stroke in HAND.get(letter, []):
			var points := PackedVector2Array()
			for pair in stroke.split(" "):
				var p := Vector2(float(pair.get_slice(",", 0)), float(pair.get_slice(",", 1)))
				p += Vector2(_shaky.randf_range(-0.14, 0.14), _shaky.randf_range(-0.14, 0.14) + lift)
				points.append(Vector2(x + (p.x + p.y * lean) * unit, at.y + caps - p.y * unit))
			_marker(points, color, maxf(caps * 0.13, 3.4))
		x += _advance(letter) * unit


## One marker stroke: round ends, and corners a hand would round off.
func _marker(points: PackedVector2Array, color: Color, width: float) -> void:
	var smooth := points
	if points.size() > 2:
		smooth = PackedVector2Array([points[0]])
		for i in range(1, points.size() - 1):
			var before := points[i].lerp(points[i - 1], 0.28)
			var after := points[i].lerp(points[i + 1], 0.28)
			for k in 5:
				var t := k / 4.0
				smooth.append(before.lerp(points[i], t).lerp(points[i].lerp(after, t), t))
		smooth.append(points[points.size() - 1])
	draw_polyline(smooth, color, width, true)
	for p in smooth:
		draw_circle(p, width / 2.0, color, true, -1.0, true)


func _hand_line(a: Vector2, b: Vector2, color: Color, width := 5.0) -> void:
	var points := PackedVector2Array()
	var side := (b - a).orthogonal().normalized()
	var bow := _shaky.randf_range(-3.0, 3.0)
	for i in 9:
		var t := i / 8.0
		points.append(a.lerp(b, t) + side * (sin(t * PI) * bow + _shaky.randf_range(-0.6, 0.6)))
	_marker(points, color, width)


func _hand_box(rect: Rect2, color: Color) -> void:
	var c := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for i in 4:
		var over: Vector2 = (c[(i + 1) % 4] - c[i]).normalized() * _shaky.randf_range(1, 6)
		_hand_line(c[i] - over * 0.4, c[(i + 1) % 4] + over, color)


func _whiteboard(rect: Rect2) -> void:
	_shaky.seed = 1010
	var d: Dictionary = data.whiteboard
	draw_rect(rect, Color("#E9ECEE"))
	var o := rect.position
	# Last week's lesson, not quite wiped off.
	for i in 5:
		draw_circle(o + Vector2(620 + i * 60, 510 + (i % 2) * 14), 34, Color(0.2, 0.3, 0.5, 0.022), true, -1.0, true)
	_hand(o + Vector2(40, 28), d.title, 36, NAVY_MARKER)
	_hand_line(o + Vector2(38, 82), o + Vector2(40 + _hand_width(d.title, 36), 79), NAVY_MARKER)
	var hub := Rect2(o + Vector2(410, 218), Vector2(196, 84))
	for i in d.pcs.size():
		var pc := Rect2(o + Vector2(44, 122 + i * 112), Vector2(236, 80))
		_hand_line(Vector2(pc.end.x + 8, pc.get_center().y), Vector2(hub.position.x - 8, hub.position.y + 16 + i * 26), BLUE_MARKER)
		_hand_box(pc, NAVY_MARKER)
		_hand(Vector2(pc.get_center().x, pc.position.y + 13), d.pcs[i][0], 24, NAVY_MARKER, true)
		_hand(Vector2(pc.get_center().x, pc.position.y + 46), d.pcs[i][1], 22, BLUE_MARKER, true)
	_hand(o + Vector2(44, 462), d.pcs_note, 21, BLUE_MARKER)
	_hand_box(hub, NAVY_MARKER)
	_hand(hub.get_center() - Vector2(0, 14), d.switch, 28, NAVY_MARKER, true)
	var road := Rect2(o + Vector2(716, 218), Vector2(214, 84))
	_hand_line(Vector2(hub.end.x + 8, hub.get_center().y), Vector2(road.position.x - 8, road.get_center().y), BLUE_MARKER)
	_hand_box(road, NAVY_MARKER)
	_hand(road.get_center() - Vector2(0, 13), d.router, 25, NAVY_MARKER, true)
	for i in d.switch_note.size():
		_hand(Vector2(hub.get_center().x, hub.end.y + 24 + i * 29), d.switch_note[i], 20, GREEN_MARKER, true)
	_hand(Vector2(road.get_center().x, road.end.y + 24), d.router_note, 20, GREEN_MARKER, true)
	# The internet: a cloud of bumps.
	var cloud := o + Vector2(888, 108)
	var bumps := PackedVector2Array()
	for i in 45:
		var a := TAU * i / 44.0
		bumps.append(cloud + Vector2(cos(a) * 128, sin(a) * 48) * (1.0 + 0.10 * absf(sin(a * 4.0 + 0.4))))
	_marker(bumps, NAVY_MARKER, 5)
	_hand(cloud - Vector2(0, 12), d.internet, 25, NAVY_MARKER, true)
	_hand_line(Vector2(road.get_center().x + 30, road.position.y - 8), cloud + Vector2(-46, 60), BLUE_MARKER)
	_hand(o + Vector2(44, 526), d.question, 27, RED_MARKER)
	var code := ""
	for letter in d.code:
		code += byte_of(letter.unicode_at(0)) + "  "
	_hand(o + Vector2(1050 - _hand_width(code, 17), 440), code.strip_edges(), 17, NAVY_MARKER)
