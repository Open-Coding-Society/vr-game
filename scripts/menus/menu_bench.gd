extends Node3D
## The two stands beside the menu: on the left the PC the player is putting
## together in the IRL chapter, on the right one server tower for each finished
## Cloud task. Which piece belongs to which task is data (data/bench.json), and
## what shows is worked out from the save, so nothing here is saved.
##
## They are only to look at: no colliders, so the pointer never lands on them,
## nothing moves, and they never reach in front of the menu. The models load on
## another thread, so the menu opens as fast as without them.

const MenuTheme := preload("res://scripts/ui/menu_theme.gd")

const DATA := "res://data/bench.json"
## The stands, by the lists in the data: which side of the menu each is on.
const SIDES := {"irl": -1.0, "cloud": 1.0}

## In a headset: how far away the stands are and how far to the side (degrees).
## The menu's edge is 32 degrees out, so there's a gap, and a glance shows them.
const VR_AWAY := 2.2
const VR_SIDE := 43.0
## On a laptop they take the middle of the strip between the menu and the
## window's edge, as far back as makes them fit with this much air on each side
## (degrees). In a window with no room for that they stay hidden.
const AIR := 0.45
const FARTHEST := 6.5

## Only the bench's own lights light it, and they light nothing else.
const LAYER := 1 << 1

var data := {}
var errors: PackedStringArray = []

var _stands := {}
## The ids of the pieces on the stands, and the model files still loading.
var _shown: Array = []
var _loading := {}


func _init() -> void:
	var read = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	if typeof(read) != TYPE_DICTIONARY:
		errors.append("%s: missing, or not a JSON object" % DATA)
		return
	data = read


func _ready() -> void:
	set_process(false)
	for side in SIDES:
		var stand := _make_stand(data.get(side, []).filter(func(p) -> bool: return p.get("marked", false)).map(func(p) -> Array: return p.place))
		stand.name = "Stand_" + side
		add_child(stand)
		_stands[side] = stand


## The ids of the pieces to show, given `is_done(task id) -> bool`.
func pieces_for(is_done: Callable) -> Array:
	var out := []
	for side in SIDES:
		var by_id := {}
		for piece in data.get(side, []):
			by_id[piece.id] = piece
		for piece in data.get(side, []):
			if piece.has("task") and not is_done.call(piece.task) or piece.has("until") and is_done.call(piece.until):
				continue
			if not piece.has("task") and not piece.has("until"):
				continue  # only there for what sits on it
			# Free Play can finish the memory before the case: what a piece
			# sits on comes with it.
			var id: String = piece.id
			while id != "" and not out.has(id):
				out.append(id)
				id = by_id[id].get("on", "")
	return out


## Shows what's done. Quick when nothing changed.
func refresh(is_done: Callable) -> void:
	var wanted := pieces_for(is_done)
	if wanted == _shown:
		return
	_shown = wanted
	for piece in _pieces():
		if piece.has("model") and not _loading.has(_file(piece)):
			_loading[_file(piece)] = null
			ResourceLoader.load_threaded_request(_file(piece))
	set_process(true)


func _process(_delta: float) -> void:
	for file in _loading:
		if _loading[file] == null and ResourceLoader.load_threaded_get_status(file) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
	finish()


## Puts the pieces on the stands, waiting for the models that aren't in yet.
func finish() -> void:
	if not is_processing():
		return
	set_process(false)
	for file in _loading:
		if _loading[file] == null:
			_loading[file] = ResourceLoader.load_threaded_get(file)
	for side in SIDES:
		var on: Node3D = _stands[side].get_node("Top")
		for old in on.get_children():
			on.remove_child(old)
			old.queue_free()
		var made := {}
		var brightest := MenuTheme.BENCH_LIGHT_ENERGY
		for piece in data.get(side, []):
			if _shown.has(piece.id):
				made[piece.id] = _make_piece(piece)
				(made[piece.on] if piece.has("on") else on).add_child(made[piece.id])
				_seat(piece, made)
				brightest = maxf(brightest, piece.get("light", 0.0))
		_light_up(_stands[side], brightest)
	_loading.clear()


## Sets a stand's light for what's on it. The table gets darker by as much as
## the light gets stronger, so both tables look the same.
func _light_up(stand: Node3D, energy: float) -> void:
	(stand.get_node("Light") as SpotLight3D).light_energy = energy
	var color := MenuTheme.BENCH_COLOR.srgb_to_linear() * (MenuTheme.BENCH_LIGHT_ENERGY / energy)
	color.a = 1.0
	for disc in ["Foot", "Stem", "Plate"]:
		((stand.get_node(disc) as MeshInstance3D).mesh as PrimitiveMesh).material.albedo_color = color.linear_to_srgb()


func _exit_tree() -> void:
	# A load that nobody picks up stays in memory.
	for file in _loading:
		if _loading[file] == null:
			ResourceLoader.load_threaded_get(file)
	_loading.clear()


func _pieces() -> Array:
	var out := []
	for side in SIDES:
		out.append_array(data.get(side, []).filter(func(p) -> bool: return _shown.has(p.id)))
	return out


static func _file(piece: Dictionary) -> String:
	var model: String = piece.model
	# The PC's parts each have a folder of their own.
	return "res://models/%s.glb" % (model.path_join(model.get_file()) if model.begins_with("ocs/") else model)


func _make_piece(piece: Dictionary) -> Node3D:
	var node: Node3D
	if piece.has("model"):
		node = _loading[_file(piece)].instantiate()
		for hidden in piece.get("hide", []):
			var part := node.find_child(hidden, true, false) as Node3D
			if part:
				part.visible = false
	elif piece.has("patch"):
		var patch := BoxMesh.new()
		patch.size = Vector3(piece.patch[0], piece.patch[1], piece.patch[2])
		node = _mesh(patch, (MenuTheme as Script).get_script_constant_map()[piece.color])
	else:
		node = _glow(piece.glow)
	node.name = "Piece_" + piece.id
	for mesh in [node] + node.find_children("*", "VisualInstance3D", true, false):
		if mesh is VisualInstance3D:
			mesh.layers = LAYER
		if mesh is GeometryInstance3D:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## Moves a piece to its snap point on what it sits on, or its place on the stand.
func _seat(piece: Dictionary, made: Dictionary) -> void:
	var node: Node3D = made[piece.id]
	if not piece.has("place"):
		var host: Node3D = made[piece.on]
		var snap := host.find_child(piece.at, true, false) as Node3D if piece.has("at") else host
		var pose := snap.transform
		var up := snap.get_parent()
		while snap != host and up != host:
			pose = (up as Node3D).transform * pose
			up = up.get_parent()
		node.transform = (Transform3D.IDENTITY if snap == host else pose) * Transform3D(Basis.IDENTITY, Vector3(0, piece.get("lift", 0.0), 0))
	else:
		var at: Array = piece.place
		node.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(piece.get("turn", 0.0))), Vector3(at[0], at[1], at[2]))
		node.scale = Vector3.ONE * float(piece.get("scale", 1.0))


func _glow(radius: float) -> MeshInstance3D:
	var dot := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = radius
	ball.height = radius
	ball.radial_segments = 16
	ball.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = MenuTheme.ACCENT
	ball.material = mat
	dot.mesh = ball
	return dot


# ---------------------------------------------------------------- the stands

## A round table facing +z: a foot, a stem and a top with room for the PC and
## what stands beside it, and a light of its own without a shadow. `marks` are
## places on the top that are marked, so an empty one is seen to be waiting.
func _make_stand(marks: Array) -> Node3D:
	var stand := Node3D.new()
	var top_under := MenuTheme.BENCH_TOP - MenuTheme.BENCH_THICK
	stand.add_child(_disc("Foot", MenuTheme.BENCH_FOOT, 0.0, MenuTheme.BENCH_THICK))
	stand.add_child(_disc("Stem", MenuTheme.BENCH_STEM, MenuTheme.BENCH_THICK, top_under))
	stand.add_child(_disc("Plate", MenuTheme.BENCH_RADIUS, top_under, MenuTheme.BENCH_TOP))
	if not marks.is_empty():
		var ring := TorusMesh.new()
		ring.outer_radius = 0.052
		ring.inner_radius = 0.048
		ring.rings = 32
		ring.ring_segments = 4
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = MenuTheme.BENCH_MARK
		ring.material = mat
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = ring
		many.instance_count = marks.size()
		for i in marks.size():
			many.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(marks[i][0], MenuTheme.BENCH_TOP, marks[i][2])))
		var rings := MultiMeshInstance3D.new()
		rings.name = "Marks"
		rings.multimesh = many
		stand.add_child(rings)
	var top := Node3D.new()
	top.name = "Top"
	top.position.y = MenuTheme.BENCH_TOP
	stand.add_child(top)
	var light := SpotLight3D.new()
	light.name = "Light"
	light.light_color = MenuTheme.BENCH_LIGHT
	light.light_energy = MenuTheme.BENCH_LIGHT_ENERGY
	light.light_cull_mask = LAYER
	light.spot_range = 3.0
	light.spot_angle = 35.0
	light.spot_attenuation = 0.6
	light.shadow_enabled = false
	stand.add_child(light)
	light.look_at_from_position(LIGHT_FROM, Vector3(0, LIGHT_AT, 0))
	return stand


func _disc(disc_name: String, radius: float, from: float, to: float) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = to - from
	mesh.radial_segments = 48
	mesh.rings = 0
	var node := _mesh(mesh, MenuTheme.BENCH_COLOR)
	node.name = disc_name
	node.position.y = (from + to) / 2.0
	node.layers = LAYER
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func _mesh(shape: PrimitiveMesh, color: Color) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.8
	shape.material = mat
	var node := MeshInstance3D.new()
	node.mesh = shape
	return node


## Where a stand's light is, in front and above, and the height it shines at:
## into the open side of the PC.
const LIGHT_FROM := Vector3(0.3, 1.75, 1.4)
const LIGHT_AT := 1.2


## Stands them where a headset's player looks past the menu's sides.
func place_in_vr() -> void:
	for side in SIDES:
		var angle: float = deg_to_rad(VR_SIDE) * SIDES[side]
		_put(side, Vector3(sin(angle), 0, -cos(angle)) * VR_AWAY, Vector3.ZERO)
	visible = true


## Stands them in the strips between the menu and the window's sides, as big as
## they get there. `menu_half` is half the menu's width, `ahead` how far it is
## in front of the camera.
func place_on_laptop(camera: Camera3D, menu_half: float, ahead: float, aspect: float) -> void:
	var inner := atan(menu_half / ahead)
	var outer := atan(tan(deg_to_rad(camera.fov) / 2.0) * aspect)
	var room := (outer - inner) / 2.0 - deg_to_rad(AIR)
	visible = room > 0.0 and MenuTheme.BENCH_RADIUS / sin(room) <= FARTHEST
	if not visible:
		return
	var away := MenuTheme.BENCH_RADIUS / sin(room)
	var eye := Vector3(camera.global_position.x, 0, camera.global_position.z)
	for side in SIDES:
		var angle: float = (inner + outer) / 2.0 * SIDES[side]
		_put(side, eye + Vector3(sin(angle), 0, -cos(angle)) * away, eye)


func _put(side: String, at: Vector3, eye: Vector3) -> void:
	_stands[side].look_at_from_position(at, eye, Vector3.UP, true)
