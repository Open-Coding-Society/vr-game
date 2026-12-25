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
##
## Phase 7 made it a real instruction panel (the calls are all optional, so a
## panel that only uses show_text() looks as it always did):
## - set_header(): a title row with the task's picture and its act's name, and
##   the steps' count ("2 of 4") on the right.
## - show_steps(): the checklist as steps. Done ones are ticked, the one you're
##   on is highlighted, and the rest are dimmed. The hint is in a quiet box under
##   the current step, and a miss shows for a moment with its icon, then fades.
## - show_result(): the success screen. The run's stars are at the right of the
##   title, where the steps' count was. The score, time and mistakes are numbers, then what the mission taught and any bonus, then a small quiet
##   footer: where the game goes next, and saving.
## Long text is drawn smaller to fit, and a full success screen draws its
## numbers on one line each. If a checklist still doesn't fit, its done steps
## fold into one row, and then the last steps become one "N more" row.
##
## The plain text (title, lines, text()) is the same as before, e.g.
## "[x] CPU socket", so logs and tests read a panel the same way.

const MenuTheme := preload("res://scripts/ui/menu_theme.gd")

## The panel's tones: the normal glass, or "done" for a success screen.
const TONE_NORMAL := &"normal"
const TONE_DONE := &"done"

## A step's state on a checklist, and the miss icon.
const STEP_DONE := &"done"
const STEP_CURRENT := &"current"
const STEP_TODO := &"todo"
const MISS_MARK := &"miss"

## How a mission writes a checklist line (scripts/missions/mission.gd): a
## mark, the step, and for a step waiting on others, "  (after: ...)".
const DONE_PREFIX := "[x] "
const TODO_PREFIX := "[  ] "
const AFTER := "  (after: "
## The steps' count in the title row, and the folded row of done steps.
const PROGRESS_FORMAT := "%d of %d"
const FOLDED_FORMAT := "%d done"
const MORE_FORMAT := "%d more"

## Panel size in the room (meters).
@export var size := Vector2(0.6, 0.32)
## Pixels per meter for the text texture; higher is sharper and costs more.
@export var pixels_per_meter := 2000
## The text size of the lines under the title (pixels in the text texture).
## A mission with a long checklist can use a smaller size to fit more lines.
@export var body_size := 40
## How long a miss stays up before it fades (seconds).
@export var miss_seconds := 4.0

## The title's text size, and the smallest a long title is shrunk to so that
## it still fits on one line (pixels in the text texture). "Connect the
## monitor, keyboard and mouse" needs 36 beside its picture and count.
const TITLE_SIZE := 64
const TITLE_SIZE_MIN := 36
## The smallest a long checklist's steps are drawn, still readable at arm's
## length (about 1.3 cm tall on a mission panel).
const BODY_SIZE_MIN := 26
## How big a star is beside the title (pixels in the text texture), and what
## show_result() takes when it shows none.
const STAR_SIZE := 56
const NO_STARS := -1
## Space between the panel's edge and its text, and the border's width.
const MARGIN := 48
const BORDER := 6

var title: String = ""
var lines: PackedStringArray = []
## The tone showing now (TONE_NORMAL or TONE_DONE).
var tone: StringName = TONE_NORMAL
## The title row's act name and picture (set_header), "" for none.
var act := ""
var icon := ""
## The current step's hint, shown in its own box ("" for none).
var hint := ""
## The last miss, and whether it's still up.
var miss := ""
var miss_showing := false
## The size the steps are drawn at now: body_size, or smaller to fit.
var step_size := 40
## How many done steps are folded into one row so the checklist fits.
var folded := 0
## How many steps at the end are left out (shown as "N more") so it fits.
var cut := 0

var _viewport: SubViewport
## The panel's background, kept so a panel with its own look can change it.
var _style: StyleBoxFlat
var _background: PanelContainer
var _column: VBoxContainer
var _header: HBoxContainer
var _icon_holder: Control
var _act_label: Label
var _title_label: Label
var _progress_box: VBoxContainer
var _progress_label: Label
var _progress_bar: ProgressBar
## The success screen's stars, in the title row (hidden without any).
var _stars_box: CenterContainer
var _stats_row: HBoxContainer
var _steps_box: VBoxContainer
var _body_label: Label
var _footer_label: Label
var _hint_box: PanelContainer
var _hint_label: Label
var _miss_row: PanelContainer
var _miss_label: Label
var _miss_tween: Tween

## What the panel is showing: plain text, steps, or the success screen.
enum Mode { TEXT, STEPS, RESULT }
var _mode := Mode.TEXT
## The steps as read from the lines: [{state, text, note}].
var _steps: Array = []
## The lines under the steps or the numbers (a note, what was taught...).
var _body: PackedStringArray = []
## The success screen's last lines, drawn small and quiet under the rest.
var _footer: PackedStringArray = []
## How many of the success screen's three stars are lit, or NO_STARS.
var _stars := NO_STARS
## The success screen's numbers: [[name, value], ...].
var _stats: Array = []
var _footer_size := MenuTheme.INFO_NOTE_MIN
## True when the numbers and the gaps are drawn small, to leave room for words.
var _compact := false
## True when the last line given to show_steps() is a miss.
var _note_is_miss := false


func _ready() -> void:
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(size * pixels_per_meter)
	# The corners outside the rounded rim are clear. (A monitor's screen has
	# square corners and is drawn by the model, so it stays solid.)
	_viewport.transparent_bg = uses_glass()
	# A panel draws itself when something on it changed (_redraw). A screen's
	# own script puts pictures and text on it, so that draws while it's seen.
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE if uses_glass() else SubViewport.UPDATE_WHEN_VISIBLE
	set_process(false)
	add_child(_viewport)

	_background = PanelContainer.new()
	_background.set_anchors_preset(Control.PRESET_FULL_RECT)
	_style = StyleBoxFlat.new()
	_style.set_border_width_all(BORDER)
	_style.set_corner_radius_all(MenuTheme.INFO_RADIUS)
	_style.set_content_margin_all(MARGIN)
	_background.add_theme_stylebox_override("panel", _style)
	if uses_glass():
		# The glass tint sits on a solid backing: missions have light walls, and
		# seen through the panel they'd wash its words out.
		var backing := Panel.new()
		backing.name = "Backing"
		backing.set_anchors_preset(Control.PRESET_FULL_RECT)
		backing.add_theme_stylebox_override("panel", MenuTheme.box(MenuTheme.PANEL, MenuTheme.CLEAR, MenuTheme.INFO_RADIUS, 0))
		_viewport.add_child(backing)
	_viewport.add_child(_background)

	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", MenuTheme.INFO_GAP)
	_background.add_child(_column)

	# The title row: picture, act over title, and the count on the right.
	_header = HBoxContainer.new()
	_header.add_theme_constant_override("separation", MenuTheme.INFO_GAP)
	_column.add_child(_header)
	_icon_holder = Control.new()
	_icon_holder.custom_minimum_size = Vector2.ONE * MenuTheme.INFO_ICON
	_icon_holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_icon_holder.visible = false
	_header.add_child(_icon_holder)
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	names.add_theme_constant_override("separation", 0)
	_header.add_child(names)
	_act_label = _label(MenuTheme.INFO_ACT_SIZE, MenuTheme.MUTED)
	_act_label.visible = false
	names.add_child(_act_label)
	_title_label = Label.new()
	_title_label.add_theme_font_size_override("font_size", TITLE_SIZE)
	# A title never makes the panel wider than its texture: it's shrunk to fit
	# (see _refresh) and, if still too long, cut short with "...".
	_title_label.clip_text = true
	_title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	names.add_child(_title_label)
	_progress_box = VBoxContainer.new()
	_progress_box.custom_minimum_size = Vector2(MenuTheme.INFO_PROGRESS_WIDTH, 0)
	_progress_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_progress_box.add_theme_constant_override("separation", MenuTheme.SPACE_XS)
	_progress_box.visible = false
	_header.add_child(_progress_box)
	_progress_label = _label(MenuTheme.INFO_ACT_SIZE, MenuTheme.MUTED)
	_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_progress_box.add_child(_progress_label)
	_progress_bar = MenuTheme.progress(0.0)
	_progress_box.add_child(_progress_bar)
	_stars_box = CenterContainer.new()
	_stars_box.name = "StarsBox"
	_stars_box.visible = false
	_header.add_child(_stars_box)

	_stats_row = HBoxContainer.new()
	_stats_row.name = "Stats"
	_stats_row.add_theme_constant_override("separation", MenuTheme.SPACE_MD)
	_column.add_child(_stats_row)

	_steps_box = VBoxContainer.new()
	_steps_box.name = "Steps"
	_steps_box.add_theme_constant_override("separation", MenuTheme.INFO_STEP_GAP)
	_column.add_child(_steps_box)

	_hint_box = PanelContainer.new()
	_hint_box.name = "Hint"
	_hint_box.add_theme_stylebox_override("panel", MenuTheme.box(MenuTheme.SURFACE, MenuTheme.CLEAR, MenuTheme.RADIUS_SM, MenuTheme.SPACE_MD))
	_hint_label = _label(MenuTheme.INFO_NOTE_SIZE, MenuTheme.MUTED)
	_hint_box.add_child(_hint_label)

	_body_label = Label.new()
	_body_label.add_theme_font_size_override("font_size", body_size)
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_column.add_child(_body_label)

	_footer_label = _label(MenuTheme.INFO_NOTE_MIN, MenuTheme.MUTED)
	_footer_label.name = "Footer"
	_footer_label.visible = false
	_column.add_child(_footer_label)

	_miss_row = PanelContainer.new()
	_miss_row.name = "Miss"
	_miss_row.add_theme_stylebox_override("panel", MenuTheme.box(MenuTheme.MISS_SOFT, MenuTheme.CLEAR, MenuTheme.RADIUS_SM, MenuTheme.SPACE_MD))
	var miss_line := HBoxContainer.new()
	miss_line.add_theme_constant_override("separation", MenuTheme.SPACE_MD)
	_miss_row.add_child(miss_line)
	var miss_icon := Mark.new(MISS_MARK, MenuTheme.INFO_MARK)
	miss_icon.name = "MissIcon"
	miss_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	miss_line.add_child(miss_icon)
	_miss_label = _label(MenuTheme.INFO_NOTE_SIZE, MenuTheme.TEXT)
	_miss_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	miss_line.add_child(_miss_label)
	_miss_row.visible = false
	_column.add_child(_miss_row)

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
	_redraw()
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


## The title row's act name (e.g. "Build a Computer") and picture, a menu
## image name (ui/images/<name>.png). "" leaves either out.
func set_header(new_act: String, new_icon: String) -> void:
	act = new_act
	icon = new_icon
	if _icon_holder == null:
		return
	for child in _icon_holder.get_children():
		child.queue_free()
	_icon_holder.visible = icon != ""
	if icon != "":
		var picture := MenuTheme.image(icon, _icon_holder.custom_minimum_size)
		picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_icon_holder.add_child(picture)
	_refresh()


## Shows a title and a list of lines (each line its own paragraph).
func show_text(new_title: String, new_lines: PackedStringArray) -> void:
	_mode = Mode.TEXT
	title = new_title
	lines = new_lines
	_refresh()


## Shows a checklist: `steps` are a mission's lines ("[x] CPU socket"),
## `note` says what just happened, and `note_is_miss` makes it a miss (shown
## with its icon, then faded). `new_hint` is the current step's hint.
func show_steps(new_title: String, steps: PackedStringArray, note := "", note_is_miss := false, new_hint := "") -> void:
	_mode = Mode.STEPS
	title = new_title
	lines = steps.duplicate()
	if note != "":
		lines.append("")
		lines.append(note)
	hint = new_hint
	_note_is_miss = note_is_miss and note != ""
	if _note_is_miss:
		_start_miss(note)
	else:
		_end_miss()
	_refresh()


## Shows the success screen: `new_lines` start with the numbers in words
## (the score line), which `new_stats` ([[name, value], ...]) draws as
## numbers; the other lines follow in order, and `new_footer` (where next,
## saving) comes last in small quiet text. `new_stars` lights that many of three
## stars beside the title.
func show_result(new_title: String, new_lines: PackedStringArray, new_stats: Array, new_footer := PackedStringArray(), new_stars := NO_STARS) -> void:
	_mode = Mode.RESULT
	title = new_title
	lines = new_lines + new_footer
	_footer = new_footer
	_stats = new_stats
	_stars = new_stars
	hint = ""
	_end_miss()
	_refresh()


## Changes only the success screen's last lines, e.g. the seconds left before the
## game goes on. The rest stays as it's drawn.
func set_footer(new_footer: PackedStringArray) -> void:
	if _mode != Mode.RESULT or new_footer == _footer:
		return
	lines = lines.slice(0, lines.size() - _footer.size()) + new_footer
	_footer = new_footer
	if _footer_label:
		_footer_label.text = "\n".join(_footer)
		_redraw()


## The words under the success screen as they're drawn.
func footer_drawn() -> String:
	return _footer_label.text


## Everything on the panel as plain text, for tests and logs.
func text() -> String:
	return "%s\n%s" % [title, "\n".join(lines)]


# ---------------------------------------------------------------- reading it

## Each step's state (STEP_DONE, STEP_CURRENT, STEP_TODO) as drawn.
func step_states() -> Array:
	return _drawn_steps().map(func(s: Dictionary) -> StringName: return s.state)


## Each step's text as drawn, without its mark.
func step_texts() -> Array:
	return _drawn_steps().map(func(s: Dictionary) -> String: return s.text)


## Each step's small line ("after: CPU socket"), "" for none.
func step_notes() -> Array:
	return _drawn_steps().map(func(s: Dictionary) -> String: return s.note)


## The title row's count, e.g. "2 of 4" ("" with no steps).
func progress_text() -> String:
	return _progress_label.text if _progress_box.visible else ""


## How many of the success screen's stars are lit, or NO_STARS.
func stars_showing() -> int:
	return _stars_box.get_child(0).get_meta("stars") if _stars_box.visible else NO_STARS


func act_label_text() -> String:
	return _act_label.text if _act_label.visible else ""


func hint_showing() -> bool:
	return _hint_box.get_parent() != null and _hint_box.visible


## Which step the hint box is under (-1 when it isn't showing).
func hint_follows_step() -> int:
	if not hint_showing():
		return -1
	var at := 0
	for child in _steps_box.get_children():
		if child == _hint_box:
			return at - 1
		if not child.is_queued_for_deletion():
			at += 1
	return -1


## The success screen's numbers as [[name, value], ...].
func stat_texts() -> Array:
	return _stats.duplicate(true) if _mode == Mode.RESULT else []


## The lines drawn under the steps or the numbers, the footer's last.
func body_lines() -> PackedStringArray:
	return _body + _footer if _mode == Mode.RESULT else _body


## The success screen's small last lines (where next, saving).
func footer_lines() -> PackedStringArray:
	return _footer if _mode == Mode.RESULT else PackedStringArray()


## True when the numbers are drawn above the lines (the success screen's order).
func stats_before_body() -> bool:
	return _stats_row.visible and _stats_row.get_index() < _body_label.get_index()


## How tall the panel's content is, and how tall it may be (pixels).
func content_height() -> float:
	return _column.get_combined_minimum_size().y


func content_room() -> float:
	return _viewport.size.y - 2.0 * (MARGIN + BORDER)


## True when the content is taller than the panel (it would be cut off), or
## wider (the numbers' names don't wrap).
func overflows() -> bool:
	return content_height() > content_room() + 1.0 or _column.get_combined_minimum_size().x > content_width() + 1.0


# ---------------------------------------------------------------- drawing

## How many more frames the panel draws itself for: a change's layout can take
## a frame or two to settle. Then its picture stays as it is, and costs nothing.
const REDRAW_FRAMES := 3
var _redraw_left := 0
var _draws_changes := false


## For a screen that only ever shows words (Open World's monitors): it's drawn
## when they change, like a panel, and not on every frame it's seen.
func draw_only_changes() -> void:
	_draws_changes = true
	_redraw()


func _redraw() -> void:
	if not (uses_glass() or _draws_changes) or _viewport == null:
		return
	_redraw_left = REDRAW_FRAMES
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	set_process(true)


func _process(_delta: float) -> void:
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_redraw_left -= 1
	# A miss that's fading changes on every frame.
	if _redraw_left <= 0 and not _miss_fading:
		set_process(false)


func _refresh() -> void:
	if _title_label == null:
		return
	_title_label.text = title
	# No title, no empty row above the lines.
	_title_label.visible = title != ""
	_title_label.add_theme_font_size_override("font_size", title_size())
	_act_label.text = act
	_act_label.visible = act != ""
	_read_lines()
	var done := _steps.filter(func(s: Dictionary) -> bool: return s.state == STEP_DONE).size()
	_progress_box.visible = _mode == Mode.STEPS and not _steps.is_empty()
	_progress_label.text = PROGRESS_FORMAT % [done, _steps.size()]
	_progress_bar.value = float(done) / maxf(1.0, _steps.size())
	_draw_stars()
	# The count's room changes the title's room, so size the title again.
	_title_label.add_theme_font_size_override("font_size", title_size())
	_body_label.text = "\n".join(_body)
	_body_label.visible = not _body.is_empty() or _mode == Mode.TEXT
	_footer_label.text = "\n".join(footer_lines())
	_footer_label.visible = _footer_label.text != ""
	_miss_label.text = miss
	_fit()
	_redraw()


func _draw_stars() -> void:
	_stars_box.visible = _mode == Mode.RESULT and _stars != NO_STARS
	if not _stars_box.visible or (_stars_box.get_child_count() > 0 and stars_showing() == _stars):
		return
	for old in _stars_box.get_children():
		_stars_box.remove_child(old)
		old.queue_free()
	_stars_box.add_child(MenuTheme.star_row(_stars, STAR_SIZE))


## Splits the lines into steps, the note and the rest, by the mode.
func _read_lines() -> void:
	_steps = []
	_body = PackedStringArray()
	match _mode:
		Mode.TEXT:
			_body = lines
		Mode.RESULT:
			_body = lines.slice(0 if _stats.is_empty() else 1, lines.size() - _footer.size())
		Mode.STEPS:
			var current_found := false
			for line in lines:
				if line.begins_with(DONE_PREFIX):
					_steps.append({"state": STEP_DONE, "text": line.substr(DONE_PREFIX.length()), "note": ""})
				elif line.begins_with(TODO_PREFIX):
					var step := line.substr(TODO_PREFIX.length())
					var note := ""
					var at := step.find(AFTER)
					if at >= 0:
						# Only the outer pair: a name can have its own, "memory (RAM)".
						note = step.substr(at + 3).trim_suffix(")")
						step = step.substr(0, at)
					# The step you're on: the first one that can be done now.
					var state := STEP_TODO
					if not current_found and note == "":
						state = STEP_CURRENT
						current_found = true
					_steps.append({"state": state, "text": step, "note": note})
				elif line != "":
					_body.append(line)
			# A miss is drawn in its own row, not with the other lines.
			if _note_is_miss and not _body.is_empty():
				_body.remove_at(_body.size() - 1)


## The steps as drawn: done ones folded into one row, and the last ones
## into "N more", when they don't fit.
func _drawn_steps() -> Array:
	var out: Array = []
	if folded > 0:
		out.append({"state": STEP_DONE, "text": FOLDED_FORMAT % folded, "note": ""})
		out.append_array(_steps.filter(func(s: Dictionary) -> bool: return s.state != STEP_DONE))
	else:
		out = _steps.duplicate()
	if cut > 0:
		out = out.slice(0, out.size() - cut)
		out.append({"state": STEP_TODO, "text": MORE_FORMAT % cut, "note": ""})
	return out


func _fill_stats() -> void:
	for child in _stats_row.get_children():
		_stats_row.remove_child(child)
		child.queue_free()
	_stats_row.visible = _mode == Mode.RESULT and not _stats.is_empty()
	if not _stats_row.visible:
		return
	for stat in _stats:
		var tile := PanelContainer.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.add_theme_stylebox_override("panel", MenuTheme.box(MenuTheme.DONE_SOFT, MenuTheme.CLEAR, MenuTheme.RADIUS_SM,
			MenuTheme.SPACE_XS if _compact else MenuTheme.SPACE_MD))
		# The name goes under its number, or beside it when room is short.
		var stack := BoxContainer.new()
		stack.vertical = not _compact
		stack.alignment = BoxContainer.ALIGNMENT_CENTER
		stack.add_theme_constant_override("separation", MenuTheme.SPACE_SM if _compact else 0)
		tile.add_child(stack)
		var value := _label(MenuTheme.INFO_STAT_SIZE_SMALL if _compact else MenuTheme.INFO_STAT_SIZE, MenuTheme.TEXT)
		value.text = str(stat[1])
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stack.add_child(value)
		var name_label := _label(MenuTheme.INFO_ACT_SIZE, MenuTheme.MUTED)
		name_label.text = str(stat[0])
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		for l in [value, name_label]:
			l.autowrap_mode = TextServer.AUTOWRAP_OFF
		stack.add_child(name_label)
		_stats_row.add_child(tile)


## Draws the text at the biggest size that fits, from body_size down to
## BODY_SIZE_MIN. If even that is too tall for a checklist, its done steps
## fold into one row, and then steps at the end go into "N more" (the current
## step always stays).
func _fit() -> void:
	folded = 0
	cut = 0
	step_size = body_size
	_compact = false
	if _mode != Mode.STEPS:
		_fit_words()
	elif not _steps.is_empty():
		# The biggest size that fits, found by halving: this runs on every part
		# that goes in, and each try measures the whole panel.
		if _estimate() > content_room():
			var fits := BODY_SIZE_MIN
			var too_big := body_size
			while too_big - fits > 1:
				step_size = (fits + too_big) / 2
				if _estimate() > content_room():
					too_big = step_size
				else:
					fits = step_size
			step_size = fits
		var done := _steps.filter(func(s: Dictionary) -> bool: return s.state == STEP_DONE).size()
		if _estimate() > content_room() and done > 1:
			folded = done
		var shown := _drawn_steps().size()
		var current := _drawn_steps().map(func(s: Dictionary) -> StringName: return s.state).find(STEP_CURRENT)
		# Keep at least the folded row, the current step and the "more" row.
		while _estimate() > content_room() and shown - cut > maxi(2, current + 2):
			cut += 1 if cut > 0 else 2
	_column.add_theme_constant_override("separation", _gap())
	_fill_stats()
	_draw_steps()


## Plain text and the success screen: the words get smaller until they fit. The
## last lines are as big as they can be and still be quieter than the words.
func _fit_words() -> void:
	for footer_size in MenuTheme.INFO_FOOTER_SIZES if not footer_lines().is_empty() else [MenuTheme.INFO_NOTE_MIN]:
		_footer_size = footer_size
		step_size = body_size
		_compact = false
		_shrink_words()
		if step_size >= footer_size + MenuTheme.INFO_FOOTER_LESS and _words_height() <= content_room():
			break
	_footer_label.add_theme_font_size_override("font_size", _footer_size)


## Before the words are smaller than INFO_BODY_EASY, the numbers above them are.
func _shrink_words() -> void:
	while _words_height() > content_room() and step_size > BODY_SIZE_MIN:
		if step_size <= MenuTheme.INFO_BODY_EASY and not _compact and not _stats.is_empty():
			_compact = true
			step_size = body_size
		else:
			step_size = maxi(BODY_SIZE_MIN, step_size - 1)


## How tall the title row, the numbers, the words and the footer are at the
## current sizes (pixels).
func _words_height() -> float:
	var names := (_font_height(_title_label.get_theme_font_size("font_size")) if title != "" else 0) + (_font_height(MenuTheme.INFO_ACT_SIZE) if act != "" else 0)
	var total := float(maxi(names, MenuTheme.INFO_ICON if icon != "" else 0))
	if _mode == Mode.RESULT and not _stats.is_empty():
		total += _gap()
		if _compact:
			total += _font_height(MenuTheme.INFO_STAT_SIZE_SMALL) + 2 * MenuTheme.SPACE_XS
		else:
			total += _font_height(MenuTheme.INFO_STAT_SIZE) + _font_height(MenuTheme.INFO_ACT_SIZE) + 2 * MenuTheme.SPACE_MD
	if not _body.is_empty():
		total += _gap() + _wrapped_height("\n".join(_body), step_size)
	if not footer_lines().is_empty():
		total += _gap() + _wrapped_height("\n".join(footer_lines()), _footer_size)
	return total


## How tall a label of `words` is, wrapped to the panel's width.
func _wrapped_height(words: String, text_size: int) -> float:
	var font := _body_label.get_theme_font("font")
	var tall := font.get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, content_width(), text_size).y
	var rows := roundi(tall / font.get_height(text_size))
	return rows * (_font_height(text_size) + _body_label.get_theme_constant("line_spacing"))


## The space between the panel's rows.
func _gap() -> int:
	return MenuTheme.SPACE_SM if _compact else MenuTheme.INFO_GAP


func _draw_steps() -> void:
	_steps_box.visible = _mode == Mode.STEPS and not _steps.is_empty()
	_body_label.add_theme_font_size_override("font_size", step_size)
	if not _steps_box.visible:
		return
	# The rows stay from one change to the next, and only what's different on
	# them changes: making them again took most of the time of a part going in.
	var steps := _drawn_steps()
	while _rows.size() > steps.size():
		var extra: Dictionary = _rows.pop_back()
		_steps_box.remove_child(extra.row)
		extra.row.queue_free()
	while _rows.size() < steps.size():
		_rows.append(_make_row())
		_steps_box.add_child(_rows[-1].row)
	if _hint_box.get_parent():
		_steps_box.remove_child(_hint_box)
	for i in steps.size():
		_fill_row(_rows[i], steps[i])
		if steps[i].state == STEP_CURRENT and hint != "" and _hint_box.get_parent() == null:
			_steps_box.add_child(_hint_box)
			_steps_box.move_child(_hint_box, _rows[i].row.get_index() + 1)
	_hint_label.add_theme_font_size_override("font_size", _note_size())
	_hint_label.text = hint
	_hint_box.visible = not miss_showing
	_miss_label.add_theme_font_size_override("font_size", _note_size())


## The checklist's rows as made: [{row, look, mark, words, note}], top to bottom.
var _rows: Array = []


func _make_row() -> Dictionary:
	var row := PanelContainer.new()
	var look := MenuTheme.box(MenuTheme.CLEAR, MenuTheme.CLEAR, MenuTheme.RADIUS_SM, MenuTheme.INFO_ROW_PAD)
	look.content_margin_top = MenuTheme.INFO_ROW_PAD_Y
	look.content_margin_bottom = MenuTheme.INFO_ROW_PAD_Y
	row.add_theme_stylebox_override("panel", look)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", MenuTheme.SPACE_MD)
	row.add_child(line)
	var mark := Mark.new(STEP_TODO, _mark_size())
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(mark)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	line.add_child(words)
	var name_label := _label(step_size, MenuTheme.MUTED)
	words.add_child(name_label)
	var note := _label(_note_size(), MenuTheme.MUTED)
	note.visible = false
	words.add_child(note)
	return {"row": row, "look": look, "mark": mark, "words": name_label, "note": note}


func _fill_row(row: Dictionary, step: Dictionary) -> void:
	var current: bool = step.state == STEP_CURRENT
	row.look.bg_color = MenuTheme.ACCENT_SOFT if current else MenuTheme.CLEAR
	row.mark.show_as(step.state, _mark_size())
	_set_label(row.words, step.text, step_size, MenuTheme.TEXT if current else MenuTheme.MUTED)
	row.note.visible = step.note != ""
	_set_label(row.note, step.note, _note_size(), MenuTheme.MUTED)


## Changes a label only where it's different, so it isn't laid out for nothing.
func _set_label(label: Label, text_now: String, text_size: int, color: Color) -> void:
	if label.text != text_now:
		label.text = text_now
	if label.get_theme_font_size("font_size") != text_size:
		label.add_theme_font_size_override("font_size", text_size)
	if label.get_theme_color("font_color") != color:
		label.add_theme_color_override("font_color", color)


## A rough height of everything at the current sizes (pixels), to choose a
## size before the layout runs. It errs on the tall side.
func _estimate() -> float:
	var width := content_width()
	var gap := float(MenuTheme.INFO_GAP)
	# The title row: the act over the title, beside the picture.
	var names := _font_height(_title_label.get_theme_font_size("font_size")) + (_font_height(MenuTheme.INFO_ACT_SIZE) if act != "" else 0)
	var total := float(maxi(names, MenuTheme.INFO_ICON if icon != "" else 0))
	var row_width := width - 2 * MenuTheme.INFO_ROW_PAD - _mark_size() - MenuTheme.SPACE_MD
	var steps := _drawn_steps()
	total += gap
	for step in steps:
		total += _text_height(step.text, step_size, row_width) + 2 * MenuTheme.INFO_ROW_PAD_Y + MenuTheme.INFO_STEP_GAP
		if step.note != "":
			total += _line_height(_note_size())
	if hint != "" and not miss_showing:
		total += _text_height(hint, _note_size(), width - 2 * MenuTheme.SPACE_MD) + 2 * MenuTheme.SPACE_MD + MenuTheme.INFO_STEP_GAP
	if not _body.is_empty():
		total += gap + _text_height("\n".join(_body), step_size, width)
	if miss_showing:
		total += gap + _text_height(miss, _note_size(), width - 2 * MenuTheme.SPACE_MD - MenuTheme.INFO_MARK - MenuTheme.SPACE_MD) + 2 * MenuTheme.SPACE_MD
	return total


## How wide the content is (pixels in the text texture).
func content_width() -> float:
	return _viewport.size.x - 2.0 * (MARGIN + BORDER)


func _text_height(words: String, text_size: int, width: float) -> float:
	var lines_tall := 0
	for paragraph in words.split("\n"):
		var w := _text_width(paragraph, text_size)
		lines_tall += maxi(1, ceili(w / maxf(1.0, width * 0.92)))
	return lines_tall * _line_height(text_size)


## How wide a line of text is at a size. Finding the size that fits asks for
## the same widths again and again, on every part that goes in, so they're kept.
static var _widths := {}


func _text_width(line: String, text_size: int) -> float:
	var key := "%d %s" % [text_size, line]
	if not _widths.has(key):
		if _widths.size() > 2000:
			_widths.clear()
		_widths[key] = _body_label.get_theme_font("font").get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
	return _widths[key]


func _line_height(text_size: int) -> int:
	return _font_height(text_size) + 2


func _font_height(text_size: int) -> int:
	return ceili(_body_label.get_theme_font("font").get_height(text_size))


## The hint's and the miss's text size: a little under the steps'.
func _note_size() -> int:
	return maxi(MenuTheme.INFO_NOTE_MIN, roundi(step_size * 0.82))


func _mark_size() -> int:
	return roundi(step_size * 0.8)


func _label(text_size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", text_size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


# ---------------------------------------------------------------- misses

func _notification(what: int) -> void:
	# The hint box is out of the tree while no step needs it: free it too.
	if what == NOTIFICATION_PREDELETE and _hint_box and _hint_box.get_parent() == null:
		_hint_box.free()


func _start_miss(text: String) -> void:
	miss = text
	miss_showing = true
	_miss_fading = false
	if _miss_row == null:
		return
	if _miss_tween:
		_miss_tween.kill()
	_miss_row.visible = true
	_miss_row.modulate.a = 1.0
	_miss_tween = _miss_row.create_tween()
	_miss_tween.tween_interval(miss_seconds)
	_miss_tween.tween_callback(func() -> void:
		_miss_fading = true
		_redraw())
	_miss_tween.tween_property(_miss_row, "modulate:a", 0.0, MenuTheme.motion(MenuTheme.INFO_FADE))
	_miss_tween.tween_callback(_miss_faded)


## True while the miss fades out.
var _miss_fading := false


func _miss_faded() -> void:
	_end_miss()
	_refresh()


func _end_miss() -> void:
	miss_showing = false
	_miss_fading = false
	if _miss_tween:
		_miss_tween.kill()
		_miss_tween = null
	if _miss_row:
		_miss_row.visible = false


# ---------------------------------------------------------------- the title

## The text size the title is drawn at: TITLE_SIZE, or smaller for a title
## that would not fit on one line.
func title_size() -> int:
	var text_size := TITLE_SIZE
	while text_size > TITLE_SIZE_MIN and title_width(text_size) > title_room():
		text_size -= 2
	return text_size


## How wide the title is at a text size (the size it's drawn at by default).
func title_width(text_size := 0) -> float:
	return _text_width(title, text_size if text_size > 0 else title_size())


## How wide a title can be (pixels in the text texture): the panel less the
## picture and the count or the stars when they're showing.
func title_room() -> float:
	var room := content_width()
	if icon != "":
		room -= MenuTheme.INFO_ICON + MenuTheme.INFO_GAP
	if _progress_box != null and _progress_box.visible:
		room -= MenuTheme.INFO_PROGRESS_WIDTH + MenuTheme.INFO_GAP
	if _stars_box != null and _stars_box.visible:
		room -= _stars_box.get_child(0).custom_minimum_size.x + MenuTheme.INFO_GAP
	return room


## A step's mark, drawn (not a font character, so it looks the same on the
## Quest): a tick in a green circle when done, a ring with a dot for the step
## you're on, a plain ring for the rest, and a cross for a miss.
class Mark extends Control:
	const Look := preload("res://scripts/ui/menu_theme.gd")
	var kind: StringName

	func _init(mark_kind: StringName, side: int) -> void:
		kind = mark_kind
		custom_minimum_size = Vector2.ONE * side
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_as(mark_kind: StringName, side: int) -> void:
		if kind != mark_kind:
			kind = mark_kind
			queue_redraw()
		custom_minimum_size = Vector2.ONE * side

	func _draw() -> void:
		var r := minf(size.x, size.y) / 2.0
		var c := size / 2.0
		var w := maxf(2.0, r * 0.18)
		match kind:
			&"done":
				draw_circle(c, r, Look.DONE)
				draw_polyline(PackedVector2Array([c + Vector2(-0.45, 0.02) * r, c + Vector2(-0.12, 0.34) * r,
					c + Vector2(0.48, -0.32) * r]), Look.ON_PRIMARY, w * 1.2, true)
			&"current":
				draw_arc(c, r - w / 2.0, 0.0, TAU, 40, Look.ACCENT, w, true)
				draw_circle(c, r * 0.4, Look.ACCENT)
			&"miss":
				draw_circle(c, r, Look.MISS)
				var d := r * 0.38
				draw_line(c + Vector2(-d, -d), c + Vector2(d, d), Look.ON_PRIMARY, w * 1.2, true)
				draw_line(c + Vector2(-d, d), c + Vector2(d, -d), Look.ON_PRIMARY, w * 1.2, true)
			_:
				draw_arc(c, r - w / 2.0, 0.0, TAU, 40, Look.FAINT, w, true)
