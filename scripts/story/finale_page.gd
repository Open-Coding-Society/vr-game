extends Control
## The web page on the monitor in "The whole trip". It comes as four packets, one
## for each strip. A strip can only be drawn once every one before it is here, as
## in a real browser, so packets that come out of order wait.

const MenuTheme := preload("res://scripts/ui/menu_theme.gd")

const STRIPS := 4
## The page's own look: a light page in a dark room.
const PAPER := Color("#E8EEF6")
const INK := Color("#14203A")
const SOFT_INK := Color("#4A5A74")
const BAR := Color("#CFDAE8")
const BRAND := Color("#1B63A8")
const TILE := Color("#D3DFEE")
const BAR_HEIGHT := 72
const EDGE := 48

## The packets that are here, in the order they came.
var arrived: Array[int] = []
var strips: Array[Control] = []
var _status: Label
var _text := {}


## `text` is the page's part of data/finales.json, filled in; `stops` the names
## of what it came through, in order; `numbers` as finale.gd's numbers().
func build(text: Dictionary, stops: Array, numbers: Array) -> void:
	_text = text
	for old in get_children():
		remove_child(old)
		old.queue_free()
	strips.clear()
	arrived.clear()
	var paper := ColorRect.new()
	paper.color = PAPER
	paper.set_anchors_preset(PRESET_FULL_RECT)
	add_child(paper)
	var all := VBoxContainer.new()
	all.set_anchors_preset(PRESET_FULL_RECT)
	all.add_theme_constant_override("separation", 0)
	add_child(all)
	all.add_child(_address_bar())
	var body := VBoxContainer.new()
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 0)
	all.add_child(body)
	strips = [_headline(), _stops(stops), _numbers(numbers), _makers()]
	var tall := [3.0, 2.3, 2.5, 1.4]
	for i in STRIPS:
		strips[i].size_flags_vertical = SIZE_EXPAND_FILL
		strips[i].size_flags_stretch_ratio = tall[i]
		strips[i].modulate.a = 0.0
		body.add_child(strips[i])
	_status = _label("", 34, SOFT_INK)
	_status.name = "Status"
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var foot := _padded(_status, BAR)
	foot.custom_minimum_size.y = 54
	all.add_child(foot)


func say(status: String) -> void:
	_status.text = status


## A packet is here. Draws every strip that can be drawn now.
func arrive(index: int, at_once := false) -> void:
	if not arrived.has(index):
		arrived.append(index)
	for i in shown():
		if strips[i].modulate.a > 0.0:
			continue
		if MenuTheme.motion() <= 0.0 or at_once or not is_inside_tree():
			strips[i].modulate.a = 1.0
		else:
			strips[i].modulate.a = 0.01
			create_tween().tween_property(strips[i], "modulate:a", 1.0, 0.35)


## How many strips are on the page: the packets that are here from the first on,
## without a gap.
func shown() -> int:
	var n := 0
	while n < STRIPS and arrived.has(n + 1):
		n += 1
	return n


func _address_bar() -> Control:
	var address := PanelContainer.new()
	address.add_theme_stylebox_override("panel", MenuTheme.box(PAPER, MenuTheme.CLEAR, MenuTheme.RADIUS_PILL, MenuTheme.SPACE_XS))
	address.size_flags_vertical = SIZE_SHRINK_CENTER
	var words := _label("   " + _text.address, 40, INK)
	words.name = "Address"
	address.add_child(words)
	var bar := _padded(address, BAR)
	bar.custom_minimum_size.y = BAR_HEIGHT
	return bar


func _headline() -> Control:
	var words := _label(_text.headline, 54, INK)
	words.name = "Headline"
	return _padded(words, MenuTheme.CLEAR)


func _stops(names: Array) -> Control:
	var words := _label("  ·  ".join(names), 34, BRAND)
	words.name = "Stops"
	return _padded(words, MenuTheme.CLEAR)


func _numbers(numbers: Array) -> Control:
	var row := HBoxContainer.new()
	row.name = "Numbers"
	row.add_theme_constant_override("separation", MenuTheme.SPACE_MD)
	for n in numbers:
		var tile := PanelContainer.new()
		tile.size_flags_horizontal = SIZE_EXPAND_FILL
		tile.size_flags_vertical = SIZE_SHRINK_CENTER
		tile.add_theme_stylebox_override("panel", MenuTheme.box(TILE, MenuTheme.CLEAR, MenuTheme.RADIUS_SM, MenuTheme.SPACE_XS))
		var words := HBoxContainer.new()
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.add_theme_constant_override("separation", MenuTheme.SPACE_SM)
		words.add_child(_one_line(n[1], 46, INK))
		words.add_child(_one_line(n[0], 34, SOFT_INK))
		tile.add_child(words)
		row.add_child(tile)
	return _padded(row, MenuTheme.CLEAR)


func _makers() -> Control:
	var words := _label(_text.makers, 34, PAPER)
	words.name = "Makers"
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return _padded(words, BRAND)


func _one_line(text: String, size_px: int, color: Color) -> Label:
	var l := _label(text, size_px, color)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l


static func _label(text: String, size_px: int, color: Color) -> Label:
	var l := MenuTheme.label(text, size_px, color)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


static func _padded(what: Control, fill: Color) -> PanelContainer:
	var around := PanelContainer.new()
	var style := MenuTheme.box(fill, MenuTheme.CLEAR, 0, 0)
	style.content_margin_left = EDGE
	style.content_margin_right = EDGE
	around.add_theme_stylebox_override("panel", style)
	around.add_child(what)
	return around
