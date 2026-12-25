extends Node3D
## The lab's wall clock, right of the instruction panel: the real time, because
## in a headset you lose track of the period. Under each digit, four dots are
## that same digit in binary (worth 8, 4, 2 and 1). Nothing says so but the
## tiny "8 4 2 1" under the first one.
##
## It changes once a minute and nothing on it blinks or counts seconds, so
## nothing moves at the edge of your eye. It isn't there when a monitor or the
## Back plate stands in front of it.

const MenuTheme := preload("res://scripts/ui/menu_theme.gd")

## Its middle, on the back wall (the laptop sees the wall up to 1.07 m).
const PLACE := Vector3(1.0, 0.93, -1.185)
const SIZE := Vector2(0.4636, 0.2074)
const DEPTH := 0.02
const CORNER := 0.022
## How far apart the digits are, and the extra gap the colon takes (meters).
const DIGIT_STEP := 0.0952
const COLON_GAP := 0.0317
const DIGIT := Vector2(0.0488, 0.083)
const DIGIT_Y := 0.0317
const STROKE := 0.0107
const DOTS_Y := -0.0415
const DOT_STEP := 0.0201
const DOT := 0.0073
## The tiny "8 4 2 1".
const WEIGHT := Vector2(0.0079, 0.0128)
const WEIGHT_Y := -0.0683
const WEIGHT_STROKE := 0.002
const WEIGHTS := [8, 4, 2, 1]
const OFF := Color("#3A4560")
## The seven strokes of a digit, as ends on a 2 by 4 grid, and which of them
## each digit has. It's all one little mesh, so the clock is one draw call.
const STROKES := [[0, 4, 2, 4], [2, 4, 2, 2], [2, 2, 2, 0], [0, 0, 2, 0], [0, 0, 0, 2], [0, 2, 0, 4], [0, 2, 2, 2]]
const LIT := ["012345", "12", "01346", "01236", "1256", "02356", "023456", "012", "0123456", "012356"]
## Countries that read the clock in 12 hours; everywhere else gets 24.
const TWELVE_HOUR := ["US", "CA", "AU", "NZ", "IN", "PH", "PK", "BD", "EG", "SA", "KR", "MY", "CO", "MX"]

## () -> {"hour": 10, "minute": 42}, the player's own time. Tests replace it.
var now: Callable = func() -> Dictionary: return Time.get_time_dict_from_system()
var twelve_hour := is_twelve_hour(OS.get_locale())
## The four digits on it now; "" is an empty place ("9:05").
var digits: Array = []

var _face := MeshInstance3D.new()
static var _paint: StandardMaterial3D


## The hour and minute as four digits: 10:42 is ["1", "0", "4", "2"].
static func digits_of(hour: int, minute: int, twelve: bool) -> Array:
	var h := hour
	if twelve:
		h = 12 if hour % 12 == 0 else hour % 12
	return ["" if twelve and h < 10 else str(h / 10), str(h % 10), str(minute / 10), str(minute % 10)]


## A digit as four bits, worth 8, 4, 2 and 1: "4" is [0, 1, 0, 0].
static func bits_of(digit: String) -> Array:
	return WEIGHTS.map(func(weight: int) -> int: return 1 if int(digit) & weight else 0)


static func is_twelve_hour(locale: String) -> bool:
	return Array(locale.get_slice(".", 0).replace("-", "_").split("_")).any(func(part: String) -> bool: return part in TWELVE_HOUR)


func _init() -> void:
	name = "WallClock"
	position = PLACE


func _ready() -> void:
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
	_face.name = "Face"
	_face.material_override = _paint
	_face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_face)
	tick()


## Shows the time now, and waits for the next minute.
func tick() -> void:
	var time: Dictionary = now.call()
	show_time(int(time.hour), int(time.minute))
	get_tree().create_timer(maxf(60.0 - float(time.get("second", 0)), 0.5)).timeout.connect(tick)


func show_time(hour: int, minute: int) -> void:
	digits = digits_of(hour, minute, twelve_hour)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_case(tool)
	for i in 4:
		var x := digit_x(i)
		if digits[i] != "":
			_digit(tool, int(digits[i]), Vector2(x, DIGIT_Y), DIGIT, STROKE, MenuTheme.TEXT)
		var bits := bits_of(digits[i])
		for k in 4:
			var at := Vector2(x + (k - 1.5) * DOT_STEP, DOTS_Y)
			_disc(tool, at, DOT, MenuTheme.ACCENT if bits[k] else OFF)
			if i == 0:
				_digit(tool, WEIGHTS[k], Vector2(at.x, WEIGHT_Y), WEIGHT, WEIGHT_STROKE, MenuTheme.MUTED)
	for y in [-0.017, 0.017]:
		_disc(tool, Vector2(0, DIGIT_Y + y), STROKE * 0.62, MenuTheme.TEXT)
	_face.mesh = tool.commit()


## Whether `thing` stands between these eyes and any part of the clock.
func is_behind(thing: GeometryInstance3D, eyes: Vector3) -> bool:
	var box := thing.global_transform * thing.get_aabb()
	if box.has_point(eyes) or box.size.length() > 3.0:
		return false  # the room itself
	for x in [-0.5, 0.0, 0.5]:
		for y in [-0.5, 0.0, 0.5]:
			var at := global_transform * Vector3(x * SIZE.x, y * SIZE.y, DEPTH)
			if box.intersects_segment(eyes, eyes.lerp(at, 0.98)):
				return true
	return false


static func digit_x(i: int) -> float:
	return (i - 1.5) * DIGIT_STEP + (COLON_GAP / 2.0 if i > 1 else -COLON_GAP / 2.0)


# --- Drawing --------------------------------------------------------------------
## A flat shape, counted clockwise as you look at it.
static func _shape(tool: SurfaceTool, points: Array, color: Color, z: float) -> void:
	for i in range(1, points.size() - 1):
		for p: Vector2 in [points[0], points[i], points[i + 1]]:
			tool.set_color(color)
			tool.add_vertex(Vector3(p.x, p.y, z))


static func _disc(tool: SurfaceTool, at: Vector2, radius: float, color: Color) -> void:
	_shape(tool, range(16).map(func(i: int) -> Vector2: return at + Vector2.from_angle(-TAU * i / 16.0) * radius), color, DEPTH + 0.001)


static func _digit(tool: SurfaceTool, digit: int, at: Vector2, size: Vector2, stroke: float, color: Color) -> void:
	var cell := Vector2((size.x - stroke) / 2.0, (size.y - stroke) / 4.0)
	for s in LIT[digit]:
		var line: Array = STROKES[int(s)]
		var a := at + (Vector2(line[0], line[1]) - Vector2(1, 2)) * cell
		var b := at + (Vector2(line[2], line[3]) - Vector2(1, 2)) * cell
		var along := (b - a).normalized() * stroke / 2.0
		var side := Vector2(along.y, -along.x)
		# A bar with pointed ends, so strokes meet in a mitre with a hair between.
		a += along * 0.18
		b -= along * 0.18
		_shape(tool, [a, a + along - side, b - along - side, b, b - along + side, a + along + side], color, DEPTH + 0.001)


## A dark rounded plate with the menus' thin light rim, and its sides.
static func _case(tool: SurfaceTool) -> void:
	for ring in [[0.0, MenuTheme.MUTED, 0.0], [0.003, MenuTheme.PANEL, 0.0005]]:
		_shape(tool, _outline(ring[0]), ring[1], DEPTH - 0.0005 + ring[2])
	var edge := _outline(0.0)
	for i in edge.size():
		var a: Vector2 = edge[i]
		var b: Vector2 = edge[(i + 1) % edge.size()]
		for p in [[a, 1], [a, 0], [b, 0], [a, 1], [b, 0], [b, 1]]:
			tool.set_color(MenuTheme.PANEL)
			tool.add_vertex(Vector3(p[0].x, p[0].y, (DEPTH - 0.0005) * p[1]))


static func _outline(inset: float) -> Array:
	var out := []
	var half := SIZE / 2.0 - Vector2.ONE * CORNER
	for corner in 4:
		var sign_x := 1.0 if corner in [0, 1] else -1.0
		var sign_y := 1.0 if corner in [0, 3] else -1.0
		for i in 7:
			out.append(Vector2(half.x * sign_x, half.y * sign_y)
				+ Vector2.from_angle(PI / 2.0 - PI / 2.0 * (corner + i / 6.0)) * (CORNER - inset))
	return out
