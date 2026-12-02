extends Control
## Story Mode's path map: a chapter's tasks as round steps on one winding
## trail, act by act, like a board-game path. Each act opens with a banner
## (its name and how much of it is done) and ends with a star you reach by
## finishing it.
##
## - Done steps are green with a check, and the trail behind them is green.
## - The next step is the big accent one with a play mark and a Start pill.
## - Locked steps are dark with a lock; planned ones (no mission yet) are
##   dashed rings.
## - Done and next steps can be pressed; they emit step_pressed.
##
## menu.gd builds it from data/story.json through story_map.gd. The names
## stay the ones the tests know: each step is "Node_<task id>" with its state
## in the "state" meta, and a playable step has a "Play_<task id>" button.
## Every color and size comes from menu_theme.gd.

const MenuTheme := preload("res://scripts/ui/menu_theme.gd")
const StoryMap := preload("res://scripts/menus/story_map.gd")

## A done or next step was pressed.
signal step_pressed(task: Dictionary)
## Every row has been placed (after build, and after each resize).
signal laid_out

## The trail's swing, step by step: from the middle out to one side, back,
## out to the other side and back (times MenuTheme.PATH_SWAY).
const SWAY := [0.0, 0.55, 1.0, 0.55, 0.0, -0.55, -1.0, -0.55]

## The next step's holder, so the page can scroll it into view; null when
## the chapter has none (all done, or only planned tasks).
var next_step: Control = null

## One entry per row, top to bottom:
## {kind: "act", control} or {kind: "step" / "goal", control, label, lit, k, d}.
var _rows: Array = []


## Builds the path for one chapter. `states` is task id -> state
## (story_map.gd's states()).
func build(chapter: Dictionary, states: Dictionary) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var k := 0
	var act_number := 0
	for act in chapter.get("acts", []):
		act_number += 1
		var playable: Array = act.tasks.filter(func(t) -> bool: return t.mission != "")
		var done: Array = playable.filter(func(t) -> bool: return states.get(t.id) == StoryMap.DONE)
		# "Act 1: Set up a pre-built PC" -> "Set up a pre-built PC": the banner
		# says ACT 1 over it already.
		var title: String = act.title
		if title.begins_with("Act ") and ": " in title:
			title = title.substr(title.find(": ") + 2)
		var banner := _banner(act_number, title, done.size(), playable.size())
		add_child(banner)
		_rows.append({"kind": "act", "control": banner})
		for task in act.tasks:
			var state: String = states.get(task.id, StoryMap.LOCKED)
			_add_step(task, state, k)
			k += 1
		var reached: bool = playable.size() > 0 and done.size() == playable.size()
		_add_goal(act_number, reached, k)
		k += 1
	resized.connect(_layout)
	_layout.call_deferred()


# ---------------------------------------------------------------- rows

## An act's banner: "ACT 1" over its title on the left; how much is done, or
## Done, or Coming soon, on the right.
func _banner(number: int, title: String, done: int, total: int) -> PanelContainer:
	var finished := total > 0 and done == total
	var banner := PanelContainer.new()
	banner.name = "Act_%d" % number
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_theme_stylebox_override("panel", MenuTheme.box(
		MenuTheme.DONE_SOFT if finished else MenuTheme.SURFACE, MenuTheme.BORDER, MenuTheme.RADIUS, MenuTheme.SPACE_MD))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", MenuTheme.SPACE_MD)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	# One line each, so the banner's height is known before it has a width.
	for line in [MenuTheme.label("ACT %d" % number, MenuTheme.SIZE_CAPTION, MenuTheme.DONE if finished else MenuTheme.ACCENT),
			MenuTheme.label(title, MenuTheme.SIZE_BODY)]:
		line.autowrap_mode = TextServer.AUTOWRAP_OFF
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		line.clip_text = true
		words.add_child(line)
	row.add_child(words)
	var status: Control
	if total == 0:
		status = MenuTheme.tag("Coming soon")
	elif finished:
		status = MenuTheme.tag("✔ Done", MenuTheme.DONE_SOFT, MenuTheme.DONE)
	else:
		var side := VBoxContainer.new()
		side.add_theme_constant_override("separation", MenuTheme.SPACE_XS)
		var count := MenuTheme.label("%d of %d done" % [done, total], MenuTheme.SIZE_SMALL, MenuTheme.MUTED)
		count.autowrap_mode = TextServer.AUTOWRAP_OFF
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		side.add_child(count)
		side.add_child(MenuTheme.progress(float(done) / total, int(MenuTheme.PATH_LABEL_WIDTH * 0.5)))
		status = side
	status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(status)
	banner.add_child(row)
	MenuTheme.pass_clicks_through(banner)
	return banner


## One task's step: a round button on the trail and its title beside it.
func _add_step(task: Dictionary, state: String, k: int) -> void:
	var id: String = task.id.replace(".", "_")
	var d: float = MenuTheme.PATH_STEP_NEXT if state == StoryMap.NEXT else MenuTheme.PATH_STEP
	var holder := Control.new()
	holder.name = "Node_" + id
	holder.set_meta("state", state)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.size = Vector2(d, d)
	holder.pivot_offset = Vector2(d, d) / 2.0
	var disc := Disc.new()
	disc.name = "Disc"
	disc.state = state
	disc.size = Vector2(d, d)
	holder.add_child(disc)
	if state == StoryMap.DONE or state == StoryMap.NEXT:
		# Round, like the step: only the disc takes the pointer, and the hover
		# and press rims follow its edge.
		var layer := RoundButton.new()
		layer.name = "Play_" + id
		layer.focus_mode = Control.FOCUS_NONE
		var r := int(d / 2.0)
		for empty in ["normal", "focus", "disabled"]:
			layer.add_theme_stylebox_override(empty, StyleBoxEmpty.new())
		layer.add_theme_stylebox_override("hover", MenuTheme.box(MenuTheme.SURFACE, MenuTheme.TEXT, r, 0))
		layer.add_theme_stylebox_override("pressed", MenuTheme.box(MenuTheme.SURFACE_HOVER, MenuTheme.ACCENT_PRESSED, r, 0))
		layer.size = Vector2(d, d)
		layer.pressed.connect(func() -> void: step_pressed.emit(task))
		holder.add_child(layer)
		MenuTheme.lift_on_hover(holder, layer)
	if state == StoryMap.NEXT:
		next_step = holder
	add_child(holder)
	var text_color := MenuTheme.TEXT if state == StoryMap.DONE or state == StoryMap.NEXT else MenuTheme.MUTED
	var start: Control = null
	if state == StoryMap.NEXT:
		start = MenuTheme.link("Start")
		start.name = "StartPill"
	var label := _side_label("Title_" + id, task.title, text_color, k, start)
	if start:
		# The pill reads as a button, so it is one: it starts the step too.
		var press := MenuTheme.click_layer("Start_" + id)
		press.add_theme_stylebox_override("hover", MenuTheme.box(MenuTheme.SURFACE, MenuTheme.ACCENT, MenuTheme.RADIUS_PILL, 0))
		press.add_theme_stylebox_override("pressed", MenuTheme.box(MenuTheme.SURFACE_HOVER, MenuTheme.ACCENT_PRESSED, MenuTheme.RADIUS_PILL, 0))
		press.pressed.connect(func() -> void: step_pressed.emit(task))
		start.add_child(press)
	_rows.append({"kind": "step", "control": holder, "label": label, "lit": state, "k": k, "d": d})


## The star at the end of an act: lit once every playable task of the act is
## done. Not a button.
func _add_goal(number: int, reached: bool, k: int) -> void:
	var d: float = MenuTheme.PATH_STEP
	var holder := Control.new()
	holder.name = "Goal_%d" % number
	holder.set_meta("reached", reached)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.size = Vector2(d, d)
	var disc := Disc.new()
	disc.name = "Disc"
	disc.state = "goal_reached" if reached else "goal"
	disc.size = Vector2(d, d)
	holder.add_child(disc)
	add_child(holder)
	var words := "Act %d complete" % number if reached else "Finish Act %d" % number
	var label := _side_label("GoalTitle_%d" % number, words, MenuTheme.DONE if reached else MenuTheme.MUTED, k, null)
	_rows.append({"kind": "goal", "control": holder, "label": label, "lit": StoryMap.DONE if reached else StoryMap.LOCKED, "k": k, "d": d})


## A step's title, on the roomier side of its step: to the left when the
## trail has swung right, otherwise to the right. `extra` (the Start pill)
## goes under the title.
func _side_label(label_name: String, text: String, color: Color, k: int, extra: Control) -> VBoxContainer:
	var on_left := _sway(k) > 0.0
	var box := VBoxContainer.new()
	box.name = label_name
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", MenuTheme.SPACE_XS)
	var title := MenuTheme.label(text, MenuTheme.SIZE_LABEL, color)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if on_left else HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(title)
	if extra:
		extra.size_flags_horizontal = Control.SIZE_SHRINK_END if on_left else Control.SIZE_SHRINK_BEGIN
		box.add_child(extra)
	MenuTheme.pass_clicks_through(box)
	add_child(box)
	return box


# ---------------------------------------------------------------- layout

func _sway(k: int) -> float:
	return SWAY[k % SWAY.size()]


## Places every row for the path's width and sets its height. Runs whenever
## the path is resized.
func _layout() -> void:
	var w := size.x
	if w <= 0.0:
		return
	var mid := w / 2.0
	# The swing, kept small enough that the biggest step stays on the page.
	var sway := clampf(mid - MenuTheme.PATH_STEP_NEXT, 0.0, MenuTheme.PATH_SWAY)
	var y := float(MenuTheme.SPACE_SM)
	for row in _rows:
		if row.kind == "act":
			var banner: Control = row.control
			banner.position = Vector2(0, y)
			banner.size = Vector2(w, 0)
			banner.size = Vector2(w, banner.get_combined_minimum_size().y)
			y += banner.size.y + MenuTheme.SPACE_MD
			continue
		var d: float = row.d
		var center := Vector2(mid + _sway(row.k) * sway, y + MenuTheme.PATH_ROW / 2.0)
		row.center = center
		var holder: Control = row.control
		holder.position = center - Vector2(d, d) / 2.0
		var label: Control = row.label
		var gap := d / 2.0 + MenuTheme.SPACE_MD
		var on_left := _sway(row.k) > 0.0
		var room := (center.x - gap) if on_left else (w - center.x - gap)
		var lw := clampf(room, 0.0, MenuTheme.PATH_LABEL_WIDTH)
		# A wrapping title is only as tall as its lines at this width, so give
		# it the width before asking for its height.
		for line in label.get_children():
			line.size = Vector2(lw, line.size.y)
		label.size = Vector2(lw, label.get_combined_minimum_size().y)
		var lx := center.x - gap - lw if on_left else center.x + gap
		label.position = Vector2(lx, center.y - label.size.y / 2.0)
		y += MenuTheme.PATH_ROW
	y += MenuTheme.SPACE_LG
	if not is_equal_approx(custom_minimum_size.y, y):
		custom_minimum_size = Vector2(0, y)
	queue_redraw()
	laid_out.emit()


## The trail: a smooth S-curve from each step to the next within an act. The
## part you've walked is green, the way into the next step is the accent,
## and the rest is a faint dashed line.
func _draw() -> void:
	var last: Dictionary = {}
	for row in _rows:
		if row.kind == "act":
			last = {}
			continue
		if not row.has("center"):
			return
		if not last.is_empty():
			# Green only between two done steps (Free Play can finish a later
			# task first), the accent into the next step, else dashed.
			var color := MenuTheme.PATH_AHEAD
			if row.lit == StoryMap.NEXT:
				color = MenuTheme.ACCENT
			elif row.lit == StoryMap.DONE and last.lit == StoryMap.DONE:
				color = MenuTheme.DONE
			_curve(last.center, row.center, color, color == MenuTheme.PATH_AHEAD)
		last = row


func _curve(a: Vector2, b: Vector2, color: Color, dashed: bool) -> void:
	var bend := Vector2(0, (b.y - a.y) * 0.5)
	var points := PackedVector2Array()
	var steps := 24
	for i in steps + 1:
		var t := float(i) / steps
		var u := 1.0 - t
		points.append(u * u * u * a + 3.0 * u * u * t * (a + bend) + 3.0 * u * t * t * (b - bend) + t * t * t * b)
	if not dashed:
		draw_polyline(points, color, MenuTheme.PATH_TRAIL_WIDTH, true)
		return
	for i in range(0, steps, 2):
		draw_line(points[i], points[i + 1], color, MenuTheme.PATH_TRAIL_WIDTH, true)


## A see-through button that only takes the pointer inside its circle.
class RoundButton extends Button:
	func _has_point(point: Vector2) -> bool:
		return point.distance_to(size / 2.0) <= size.x / 2.0


## A round step, drawn: a darker lip under it so it reads as a button, the
## face in its state's color, and its mark (check, play, lock, dots or star).
class Disc extends Control:
	var state := ""

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := size.x / 2.0
		var c := Vector2(r, r)
		var lip := Vector2(0, MenuTheme.PATH_LIP)
		match state:
			StoryMap.DONE:
				draw_circle(c + lip, r, MenuTheme.DONE_DEEP, true, -1.0, true)
				draw_circle(c, r, MenuTheme.DONE, true, -1.0, true)
				draw_polyline(PackedVector2Array([c + Vector2(-0.36, 0.02) * r, c + Vector2(-0.1, 0.28) * r, c + Vector2(0.38, -0.24) * r]),
					MenuTheme.ON_PRIMARY, r * 0.14, true)
			StoryMap.NEXT:
				draw_arc(c, r + MenuTheme.SPACE_SM, 0.0, TAU, 64, MenuTheme.PATH_HALO, MenuTheme.SPACE_XS, true)
				draw_circle(c + lip, r, MenuTheme.ACCENT_DEEP, true, -1.0, true)
				draw_circle(c, r, MenuTheme.ACCENT, true, -1.0, true)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-0.2, -0.34) * r, c + Vector2(-0.2, 0.34) * r, c + Vector2(0.38, 0.0) * r]),
					MenuTheme.ON_PRIMARY)
			StoryMap.PLANNED:
				for i in 16:
					var from := TAU * i / 16.0
					draw_arc(c, r - MenuTheme.BORDER_WIDTH, from, from + TAU / 32.0, 6, MenuTheme.FAINT, MenuTheme.BORDER_WIDTH * 2.0, true)
				for x in [-0.3, 0.0, 0.3]:
					draw_circle(c + Vector2(x, 0.0) * r, r * 0.08, MenuTheme.FAINT, true, -1.0, true)
			"goal", "goal_reached":
				var lit := state == "goal_reached"
				draw_circle(c + lip, r, MenuTheme.DONE_DEEP if lit else MenuTheme.PATH_SHADOW, true, -1.0, true)
				draw_circle(c, r, MenuTheme.DONE if lit else MenuTheme.LOCKED, true, -1.0, true)
				if not lit:
					draw_arc(c, r, 0.0, TAU, 64, MenuTheme.BORDER, MenuTheme.BORDER_WIDTH, true)
				var star := PackedVector2Array()
				for i in 10:
					var reach := 0.5 if i % 2 == 0 else 0.22
					var angle := -PI / 2.0 + PI * i / 5.0
					star.append(c + Vector2(cos(angle), sin(angle)) * r * reach)
				draw_colored_polygon(star, MenuTheme.ON_PRIMARY if lit else MenuTheme.FAINT)
			_:
				# Locked: dark, with a lock.
				draw_circle(c + lip, r, MenuTheme.PATH_SHADOW, true, -1.0, true)
				draw_circle(c, r, MenuTheme.LOCKED, true, -1.0, true)
				draw_arc(c, r, 0.0, TAU, 64, MenuTheme.BORDER, MenuTheme.BORDER_WIDTH, true)
				draw_arc(c + Vector2(0.0, -0.06) * r, r * 0.2, PI, TAU, 16, MenuTheme.FAINT, r * 0.09, true)
				draw_rect(Rect2(c + Vector2(-0.3, -0.06) * r, Vector2(0.6, 0.44) * r), MenuTheme.FAINT)
