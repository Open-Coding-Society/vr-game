extends Node3D
## A flat 3D panel that shows a title and lines of text: mission intros,
## checklists, hints and the success screen.
##
## VR rule 4: normal screen UI (CanvasLayer) doesn't show up in the headset, so
## the text is drawn in a SubViewport and shown on a quad in the room. The
## panel builds its own nodes, so a scene only places it and calls show_text().
##
## Its colors are the menus' (scripts/ui/menu_theme.gd): the dark glass, the
## thin light rim and the theme's text, see-through or solid as "Reduce
## transparency" says. A mission's success screen uses the "done" tone: the
## theme's green on the title and rim (set_tone).

const MenuTheme := preload("res://scripts/ui/menu_theme.gd")

## The panel's tones: the normal glass, or "done" for a success screen.
const TONE_NORMAL := &"normal"
const TONE_DONE := &"done"

## Panel size in the room (meters).
@export var size := Vector2(0.6, 0.32)
## Pixels per meter for the text texture; higher is sharper and costs more.
@export var pixels_per_meter := 2000
## The text size of the lines under the title (pixels in the text texture).
## A mission with a long checklist can use a smaller size to fit more lines.
@export var body_size := 40

## The title's text size, and the smallest a long title is shrunk to so that
## it still fits on one line (pixels in the text texture).
const TITLE_SIZE := 64
const TITLE_SIZE_MIN := 40
## Space between the panel's edge and its text, and the border's width.
const MARGIN := 48
const BORDER := 6

var title: String = ""
var lines: PackedStringArray = []
## The tone showing now (TONE_NORMAL or TONE_DONE).
var tone: StringName = TONE_NORMAL

var _viewport: SubViewport
## The panel's background, kept so a panel with its own look can change it.
var _style: StyleBoxFlat
var _title_label: Label
var _body_label: Label


func _ready() -> void:
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(size * pixels_per_meter)
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)

	var background := PanelContainer.new()
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	_style = StyleBoxFlat.new()
	_style.set_border_width_all(BORDER)
	_style.set_corner_radius_all(24)
	_style.set_content_margin_all(MARGIN)
	background.add_theme_stylebox_override("panel", _style)
	_viewport.add_child(background)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 24)
	background.add_child(column)

	_title_label = Label.new()
	_title_label.add_theme_font_size_override("font_size", TITLE_SIZE)
	# A title never makes the panel wider than its texture: it's shrunk to fit
	# (see _refresh) and, if still too long, cut short with "...".
	_title_label.clip_text = true
	_title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	column.add_child(_title_label)

	_body_label = Label.new()
	_body_label.add_theme_font_size_override("font_size", body_size)
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_body_label)

	var quad := QuadMesh.new()
	quad.size = size
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = _viewport.get_texture()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var screen := MeshInstance3D.new()
	screen.name = "Screen"
	screen.mesh = quad
	screen.material_override = material
	add_child(screen)

	if uses_glass():
		# MenuTheme.set_solid() reaches every glass panel through this group.
		add_to_group(&"menu_glass_screens")
	refresh_glass()
	_refresh()


## True for a panel in the menus' glass look. A panel with a look of its own
## (a PC's monitor screen) says false and keeps its own colors.
func uses_glass() -> bool:
	return true


## Gives the panel the theme's colors for its tone: the glass (see-through, or
## solid with Reduce transparency on), the rim, and the text.
func refresh_glass() -> void:
	if _style == null:
		return
	_title_label.add_theme_color_override("font_color", MenuTheme.DONE if tone == TONE_DONE else MenuTheme.TEXT)
	_body_label.add_theme_color_override("font_color", MenuTheme.TEXT)
	if not uses_glass():
		return
	_style.bg_color = MenuTheme.glass_color()
	_style.border_color = MenuTheme.DONE if tone == TONE_DONE else MenuTheme.RIM


## Sets the panel's tone: TONE_NORMAL, or TONE_DONE for a success screen.
func set_tone(new_tone: StringName) -> void:
	tone = new_tone
	refresh_glass()


## Shows a title and a list of lines (each line its own paragraph).
func show_text(new_title: String, new_lines: PackedStringArray) -> void:
	title = new_title
	lines = new_lines
	_refresh()


## Everything on the panel as plain text, for tests and logs.
func text() -> String:
	return "%s\n%s" % [title, "\n".join(lines)]


func _refresh() -> void:
	if _title_label == null:
		return
	_title_label.text = title
	# No title, no empty row above the lines.
	_title_label.visible = title != ""
	_title_label.add_theme_font_size_override("font_size", title_size())
	_body_label.text = "\n".join(lines)


## The text size the title is drawn at: TITLE_SIZE, or smaller for a title
## that would not fit on one line.
func title_size() -> int:
	var text_size := TITLE_SIZE
	while text_size > TITLE_SIZE_MIN and title_width(text_size) > title_room():
		text_size -= 2
	return text_size


## How wide the title is at a text size (the size it's drawn at by default).
func title_width(text_size := 0) -> float:
	var font := _title_label.get_theme_font("font")
	return font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size if text_size > 0 else title_size()).x


## How wide a title can be (pixels in the text texture).
func title_room() -> float:
	return _viewport.size.x - 2.0 * (MARGIN + BORDER)
