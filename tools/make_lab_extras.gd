extends SceneTree
## Makes the lab's extras (scripts/room/lab_extras.gd) from models/ocs, simple
## shapes and the words in data/lab.json. Needs a real window. Run it, then
## import, after changing data/lab.json, tools/lab_prints.gd, or one of the
## models or places used here:
##
##   godot --path . --script res://tools/make_lab_extras.gd
##   godot --path . --headless --import
##
## It writes models/room/:
##   lab_prints.png        everything printed, and the simple shapes' colors
##   lab_pieces.png, _orm  the models' pictures, side by side at half size or less
##   lab_extras.scn        one mesh per side of the room and picture
##
## A model costs a draw call or more each; here a whole wall is one. The
## models come out with fewer triangles too, as they're only seen from afar.

const Prints := preload("res://tools/lab_prints.gd")
const LabExtras := preload("res://scripts/room/lab_extras.gd")
const OUT := "res://models/room/"

const PIECES_SIZE := 2048
const ORM_SIZE := 1024
## Each model: the size of its square in the pieces picture (pixels), the most
## triangles it keeps, and pieces of it that are left out or glow.
const MODELS := {
	"cooler_starter": [512, 2600], "gpu_mid": [512, 4200], "net_switch": [512, 1600], "cloud/cloud_server_tower": [512, 1600],
	"server": [512, 1800], "patch_panel": [512, 2600], "desk": [512, 832], "ocs_monitor": [512, 900], "pc_tower": [512, 1900],
	"net_router": [512, 1300], "ocs_keyboard": [512, 900],
	"mouse": [256, 700], "usb_stick": [256, 368], "cloud/cloud_packet": [256, 160], "shipping_box": [256, 204], "wifi_ap": [256, 900],
	"tool_multimeter": [256, 1500], "tool_screwdriver": [256, 700], "tool_flashlight": [256, 700], "tool_paste_syringe": [256, 600],
	"tool_snips": [256, 524], "tool_label_maker": [256, 1000], "tool_cable_tester": [256, 900], "tool_crimper": [256, 728],
	"tool_wrist_strap": [256, 1300], "tool_cable_ties": [256, 800],
}
## Models whose detail is too fine to simplify (24 jacks with their contacts):
## triangles smaller than this are left out instead (square meters).
const TOO_SMALL := {"patch_panel": 4e-6, "tool_wrist_strap": 1.5e-6}
const LEFT_OUT := ["desk_riser", "ocs_monitor_screen", "pc_tower_panel_left"]
const GLOWS := ["*_led", "*_leds"]

const RIGHT := 3.6
const BACK := -1.2
const FRONT := 3.6
const LEFT := -3.6
## The lab PCs' bench is as high as the player's desk (the desk model's top
## slides up from 0.74 m).
const BENCH_TOP := 0.9
const BENCHES := [0.0, 1.52]

var data: Dictionary
var room: Node3D
var _tiles := {}
var _models := {}
var _batches := {}
var _shade := {"points": PackedVector3Array(), "uvs": PackedVector2Array(), "halves": PackedVector2Array(), "colors": PackedColorArray(), "corners": PackedInt32Array()}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	data = LabExtras.data()
	room = load("res://scenes/room.tscn").instantiate()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for id in MODELS:
		_models[id] = _read_model(id)
	_save_pieces()
	await _save_prints()
	_shelf()
	_rack()
	_tool_board()
	_back_wall()
	_right_wall()
	_far_walls()
	_shadows()
	_save_meshes()
	room.free()
	quit(0)


# --- Pictures ---------------------------------------------------------------------
func _path(id: String) -> String:
	return "res://models/%s.glb" % id if "/" in id else "res://models/ocs/%s/%s.glb" % [id, id]


func _save_pieces() -> void:
	var color := Image.create(PIECES_SIZE, PIECES_SIZE, false, Image.FORMAT_RGB8)
	var orm := Image.create(ORM_SIZE, ORM_SIZE, false, Image.FORMAT_RGB8)
	color.fill(Color(0.5, 0.5, 0.5))
	orm.fill(Color(1, 0.8, 0))
	var at := Vector2i.ZERO
	var half := 0  # where in a 512 square the next 256 one goes
	for id in MODELS:
		var size: int = MODELS[id][0]
		var place := at
		if size == 256:
			place += Vector2i(half % 2, half / 2) * 256
			half = (half + 1) % 4
		if size == 512 or half == 0:
			at.x += 512
			if at.x >= PIECES_SIZE:
				at = Vector2i(0, at.y + 512)
		_tiles[id] = Rect2(Vector2(place) / PIECES_SIZE, Vector2.ONE * size / PIECES_SIZE)
		var base: String = _path(id).get_basename() + "_" + id.get_file()
		for map in [["_basecolor.png", color, 1], ["_orm.png", orm, 2]]:
			var picture := Image.load_from_file(ProjectSettings.globalize_path(base + map[0]))
			picture.convert(Image.FORMAT_RGB8)
			if id == "shipping_box" and map[2] == 1:
				picture.adjust_bcs(0.94, 1.0, 0.72)  # the lab's light makes its brown shout
			picture.resize(size / map[2], size / map[2], Image.INTERPOLATE_LANCZOS)
			map[1].blit_rect(picture, Rect2i(Vector2i.ZERO, picture.get_size()), place / map[2])
	assert(at.y < PIECES_SIZE or at.x == 0)
	color.save_png(ProjectSettings.globalize_path(OUT + "lab_pieces.png"))
	orm.save_png(ProjectSettings.globalize_path(OUT + "lab_pieces_orm.png"))


func _save_prints() -> void:
	var view := SubViewport.new()
	view.size = Prints.SIZE
	view.msaa_2d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var prints := Prints.new()
	prints.size = Prints.SIZE
	prints.data = data
	var board := _placed("ToolBoard/Board")
	for tool in data.tools:
		var at := board.affine_inverse() * _snap("ToolBoard/Board", "snap_tool_" + tool.id)
		var flat := PackedVector2Array()
		var model: Dictionary = _models["tool_" + tool.id]
		for corner in model.corners:
			var p: Vector3 = at * model.points[corner]
			flat.append(Vector2(p.x, p.y))
		prints.silhouettes[tool.id] = flat
	view.add_child(prints)
	root.add_child(view)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	image.save_png(ProjectSettings.globalize_path(OUT + "lab_prints.png"))
	view.queue_free()


# --- Models ---------------------------------------------------------------------
## A model as one list of corners: {points, normals, uvs, glows, corners}.
func _read_model(id: String) -> Dictionary:
	var model: Node3D = load(_path(id)).instantiate()
	var out := {"points": PackedVector3Array(), "normals": PackedVector3Array(), "uvs": PackedVector2Array(), "glows": PackedFloat32Array(), "corners": PackedInt32Array()}
	var meshes := model.find_children("*", "MeshInstance3D", true, false).filter(
		func(m: MeshInstance3D) -> bool: return not LEFT_OUT.has(String(m.name)))
	var total := 0
	for m: MeshInstance3D in meshes:
		total += m.mesh.surface_get_array_index_len(0) / 3
	for m: MeshInstance3D in meshes:
		var arrays := m.mesh.surface_get_arrays(0)
		var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if TOO_SMALL.has(id):
			corners = _without_small(arrays[Mesh.ARRAY_VERTEX], corners, TOO_SMALL[id])
		if total > MODELS[id][1]:
			corners = _fewer(arrays, maxi(corners.size() / 3 * MODELS[id][1] / total, 12))
		var at := _within(m, model)
		if id == "desk" and String(m.name) != "desk_base":
			at.origin.y += BENCH_TOP - 0.74
		var glow := 1.0 if GLOWS.any(func(p: String) -> bool: return String(m.name).match(p)) else 0.0
		var new := {}
		for corner in corners:
			if not new.has(corner):
				new[corner] = out.points.size()
				out.points.append(at * arrays[Mesh.ARRAY_VERTEX][corner])
				out.normals.append((at.basis * arrays[Mesh.ARRAY_NORMAL][corner]).normalized())
				out.uvs.append(arrays[Mesh.ARRAY_TEX_UV][corner])
				out.glows.append(glow)
			out.corners.append(new[corner])
	model.free()
	print("%s: %d triangles of %d" % [id, out.corners.size() / 3, total])
	return out


## The same surface with about this many triangles: the level of detail that
## comes closest.
func _fewer(arrays: Array, wanted: int) -> PackedInt32Array:
	var mesh := ImporterMesh.new()
	mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.generate_lods(25.0, 60.0, [])
	var best: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in mesh.get_surface_lod_count(0):
		var corners := mesh.get_surface_lod_indices(0, i)
		if absf(log(corners.size() / 3.0 / wanted)) < absf(log(best.size() / 3.0 / wanted)):
			best = corners
	return best


func _without_small(points: PackedVector3Array, corners: PackedInt32Array, area: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in range(0, corners.size(), 3):
		var a := points[corners[i]]
		if (points[corners[i + 1]] - a).cross(points[corners[i + 2]] - a).length() / 2.0 >= area:
			out.append_array([corners[i], corners[i + 1], corners[i + 2]])
	return out


static func _within(node: Node3D, top: Node) -> Transform3D:
	var at := Transform3D()
	var up: Node = node
	while up != top:
		at = (up as Node3D).transform * at
		up = up.get_parent()
	return at


func _placed(path: String) -> Transform3D:
	return _within(room.get_node(path), room)


func _snap(path: String, snap: String) -> Transform3D:
	return _within(room.get_node(path).find_child(snap, true, false), room)


# --- Putting things together --------------------------------------------------------
func _batch(id: String) -> Dictionary:
	if not _batches.has(id):
		_batches[id] = {"points": PackedVector3Array(), "normals": PackedVector3Array(), "uvs": PackedVector2Array(),
			"colors": PackedColorArray(), "corners": PackedInt32Array(), "boxes": {}}
	return _batches[id]


func _bit(thing: String) -> float:
	return (LabExtras.things().find(thing) + 1) / 255.0


## Puts a model in a batch. `thing` is what it belongs to ("" is always there).
func _put(batch_id: String, model_id: String, at: Transform3D, thing := "") -> void:
	var batch := _batch(batch_id + "Pieces")
	var model: Dictionary = _models[model_id]
	var tile: Rect2 = _tiles[model_id]
	var start: int = batch.points.size()
	var turn := at.basis.orthonormalized()
	for i in model.points.size():
		batch.points.append(at * model.points[i])
		batch.normals.append(turn * model.normals[i])
		batch.uvs.append(tile.position + model.uvs[i] * tile.size)
		batch.colors.append(Color(_bit(thing), model.glows[i], 0))
	for corner in model.corners:
		batch.corners.append(start + corner)
	_grow_box(batch, thing, start)


## Remembers how big each thing is, for the tests.
func _grow_box(batch: Dictionary, thing: String, start: int) -> void:
	if thing == "":
		return
	var box := AABB(batch.points[start], Vector3.ZERO)
	for i in range(start, batch.points.size()):
		box = box.expand(batch.points[i])
	batch.boxes[thing] = batch.boxes[thing].merge(box) if batch.boxes.has(thing) else box


## Four corners, clockwise as you look at them.
func _face(batch: Dictionary, corners: Array, uvs: Array, thing: String, glow: float) -> void:
	var start: int = batch.points.size()
	var normal: Vector3 = (corners[2] - corners[0]).cross(corners[1] - corners[0]).normalized()
	for i in 4:
		batch.points.append(corners[i])
		batch.normals.append(normal)
		batch.uvs.append(uvs[i] / Vector2(Prints.SIZE))
		batch.colors.append(Color(_bit(thing), glow, 0))
	for i in [0, 1, 2, 0, 2, 3]:
		batch.corners.append(start + i)


## A box in one flat color, in the middle of `at`.
func _box(batch_id: String, at: Transform3D, size: Vector3, color: String, thing := "", glow := 0.0) -> void:
	var batch := _batch(batch_id + "Prints")
	var uv: Vector2 = Prints.swatch(color)
	for axis in 3:
		for side in [-1.0, 1.0]:
			var out := Vector3.ZERO
			out[axis] = side * size[axis] / 2.0
			var a := Vector3.ZERO
			var b := Vector3.ZERO
			a[(axis + 1) % 3] = size[(axis + 1) % 3] / 2.0
			b[(axis + 2) % 3] = size[(axis + 2) % 3] / 2.0 * side
			_face(batch, [at * (out - a + b), at * (out + a + b), at * (out + a - b), at * (out - a - b)], [uv, uv, uv, uv], thing, glow)


## A print on the front (local +Z) of `at`, `depth` thick with sides in a flat color.
func _print(batch_id: String, at: Transform3D, size: Vector2, region: Rect2, depth := 0.0, side := "white", thing := "", glow := 0.0) -> void:
	var batch := _batch(batch_id + "Prints")
	var x := size.x / 2.0
	var y := size.y / 2.0
	# Half a pixel in, so the neighbors don't bleed over the edge.
	var r := region.grow(-1.0)
	var start: int = batch.points.size()
	_face(batch, [at * Vector3(-x, y, depth), at * Vector3(x, y, depth), at * Vector3(x, -y, depth), at * Vector3(-x, -y, depth)],
		[r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)], thing, glow)
	_grow_box(batch, thing, start)
	if depth > 0.0:
		_box(batch_id, at * Transform3D(Basis(), Vector3(0, 0, depth / 2.0 - 0.0006)), Vector3(size.x, size.y, depth - 0.0012), side, thing)


## A cable: a round tube through these points.
func _cable(batch_id: String, points: Array, radius: float, color: String) -> void:
	var batch := _batch(batch_id + "Prints")
	var uv: Vector2 = Prints.swatch(color) / Vector2(Prints.SIZE)
	var curve := Curve3D.new()
	for i in points.size():
		var pull: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]) / 6.0
		curve.add_point(points[i], -pull, pull)
	curve.bake_interval = 0.08
	var along := curve.get_baked_points()
	var start: int = batch.points.size()
	var side := Vector3.ZERO
	for i in along.size():
		var ahead := (along[mini(i + 1, along.size() - 1)] - along[maxi(i - 1, 0)]).normalized()
		if side == Vector3.ZERO:
			side = ahead.cross(Vector3(0.3, 0.2, 0.9)).normalized()
		side = (side - ahead * side.dot(ahead)).normalized()
		for k in 6:
			var out := side.rotated(ahead, TAU * k / 6.0)
			batch.points.append(along[i] + out * radius)
			batch.normals.append(out)
			batch.uvs.append(uv)
			batch.colors.append(Color(0, 0, 0))
			if i > 0:
				var a := start + (i - 1) * 6 + k
				var b := start + (i - 1) * 6 + (k + 1) % 6
				batch.corners.append_array([a, a + 6, b, b, a + 6, b + 6])


## Standing on a wall and facing the room: +X is to the right as you look at it.
static func _on_wall(wall: String, along: float, y: float) -> Transform3D:
	match wall:
		"back":
			return Transform3D(Basis(), Vector3(along, y, BACK))
		"right":
			return Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(RIGHT, y, along))
		"front":
			return Transform3D(Basis(Vector3.UP, PI), Vector3(along, y, FRONT))
		_:
			return Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(LEFT, y, along))


static func _at(x: float, y: float, z: float, turn := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), Vector3(x, y, z))


# --- The room ---------------------------------------------------------------------
## One thing for each act, on the spots a laptop can see too, with a plate on
## the shelf's edge under it. Bins on top.
func _shelf() -> void:
	var shelf := _placed("PartsShelf/Shelf")
	var spot := func(snap: String) -> Vector3: return shelf.affine_inverse() * _snap("PartsShelf/Shelf", snap).origin
	var mid: float = spot.call("snap_mid_psu").y
	var low: float = spot.call("snap_starter_psu").y
	# A little left of the snaps, or the Back plate is in front of them on a laptop.
	var x := [spot.call("snap_mid_gpu").x - 0.055, spot.call("snap_mid_psu").x - 0.06]
	# On the bottom board the desk hides those two spots, so further left there.
	var far := [-0.33, -0.07]
	var put := func(model: String, at: Vector3, turn: float, thing: String, tilt := Basis()) -> void:
		_put("Front", model, shelf * Transform3D(Basis(Vector3.UP, deg_to_rad(turn)) * tilt, at), thing)
	put.call("mouse", Vector3(x[0] - 0.03, mid, 0.075), 20.0, "act_irl_1")
	put.call("usb_stick", Vector3(x[0] + 0.055, mid + 0.006, 0.11), -35.0, "act_irl_1", Basis(Vector3.RIGHT, PI / 2.0))
	put.call("cooler_starter", Vector3(x[1], mid + 0.0072, 0.07), 200.0, "act_irl_2")
	# The card stands on its edge in its bracket's corner, fans to the room.
	put.call("gpu_mid", Vector3(x[0], low + 0.0085, 0.02), 188.0, "act_irl_3")
	put.call("net_switch", Vector3(x[1], low, 0.06), -14.0, "act_irl_4")
	put.call("cloud/cloud_packet", Vector3(far[0], 0.15, 0.06), 25.0, "act_cloud_1")
	_put("Front", "cloud/cloud_server_tower", shelf * Transform3D(Basis(Vector3.UP, deg_to_rad(-20)).scaled(Vector3.ONE * 0.13), Vector3(far[1], 0.15, 0.04)), "act_cloud_2")
	for i in data.shelf.size():
		var edge: float = [mid, mid, low, low, 0.15, 0.15][i] - 0.032
		_print("Front", shelf * Transform3D(Basis(), Vector3((far if i > 3 else x)[i % 2], edge, 0.1512)), Vector2(0.24, 0.0375), Prints.plate(i), 0.002, "navy", data.shelf[i].id)
	for i in 4:
		var bin := shelf * Transform3D(Basis(Vector3.UP, deg_to_rad([1.5, -2.0, 0.5, -1.0][i])), Vector3(-0.435 + i * 0.29, 1.5, 0.0))
		_box("Front", bin * _at(0, 0.075, 0), Vector3(0.255, 0.15, 0.25), "bin")
		_box("Front", bin * _at(0, 0.159, 0), Vector3(0.272, 0.018, 0.268), "lid")
		_print("Front", bin * _at(0, 0.075, 0.1255), Vector2(0.2, 0.0367), Prints.tag(i), 0.001, "white")


func _rack() -> void:
	var gap := Vector3(0, 0, 0.0002)
	var u := func(n: int) -> Transform3D: return _snap("RackCorner/ServerRack", "snap_u_%d" % n).translated(gap)
	_put("Front", "patch_panel", u.call(12))
	for n in [10, 8, 6]:
		_put("Front", "server", u.call(n), "rack")
		# The model's own lights are 3 mm: too small to see from the desk.
		for i in 4:
			_box("Front", (u.call(n) as Transform3D) * _at(-0.152 + i * 0.1015 + 0.036, 0.010, 0.030), Vector3(0.012, 0.0045, 0.003), "led", "rack", 1.0)
	# The lab's cables come down from the tray to the back of the panel.
	var panel: Vector3 = (u.call(12) as Transform3D).origin + Vector3(0, 0.022, -0.1)
	var tray := _snap("RackCorner/Corner", "snap_tray").origin
	for i in 5:
		var x := panel.x - 0.12 + i * 0.06
		var lane := tray.z - 0.06 + i * 0.03
		_cable("Front", [Vector3(-1.32, 3.02, lane), Vector3(-1.36, 2.5, lane), Vector3(-1.55, tray.y + 0.012, lane), Vector3(-2.2, tray.y + 0.012, lane + 0.01),
			Vector3(x + 0.18, tray.y + 0.012, lane), Vector3(x + 0.02, tray.y - 0.12, lane + 0.05), Vector3(panel.x - 0.02 + i * 0.012, 1.5, panel.z - 0.12 + i * 0.008),
			Vector3(x, 0.8, panel.z - 0.09), Vector3(x, panel.y, panel.z)], 0.0042, "blue_cable" if i != 3 else "grey_cable")


func _tool_board() -> void:
	var board := _placed("ToolBoard/Board")
	_print("Front", board * Transform3D(Basis(), Vector3(0, 0.5625, 0.0156)), Vector2(1.35, 0.875), Prints.region("tools"))
	for tool in data.tools:
		_put("Front", "tool_" + tool.id, _snap("ToolBoard/Board", "snap_tool_" + tool.id), tool.id)


func _back_wall() -> void:
	_framed("Front", _on_wall("back", 0.32, 1.86), Vector2(1.3, 0.8), "cables")


## A poster on a thin board, held by two clips.
func _framed(batch: String, at: Transform3D, size: Vector2, region: String) -> void:
	_print(batch, at, size, Prints.region(region), 0.008, "white")
	for side in [-1, 1]:
		_box(batch, at * _at(side * size.x * 0.32, size.y / 2.0, 0.008), Vector3(0.05, 0.024, 0.016), "dark")


## The lab's two other PCs on their bench, their router and switch on the shelf
## above, and the whiteboard that draws exactly this network.
func _right_wall() -> void:
	for i in BENCHES.size():
		var bench := _at(RIGHT - 0.4, 0, BENCHES[i], -90.0)
		_put("Right", "desk", bench)
		var top := BENCH_TOP + 0.002
		_put("Right", "ocs_monitor", bench * _at(0.08, top, -0.13, -4.0))
		_print("Right", bench * _at(0.08, top, -0.13, -4.0) * _at(0, 0.267, 0.0094), Vector2(0.527, 0.296), Prints.region("screen_%d" % i), 0.0, "white", "", 0.85)
		var tower := bench * _at(-0.52, BENCH_TOP, -0.08, 8.0)
		_put("Right", "pc_tower", tower)
		_box("Right", tower * _at(-0.114, 0.245, 0), Vector3(0.004, 0.466, 0.45), "dark")
		_put("Right", "ocs_keyboard", bench * _at(0.05, top, 0.12, 2.0))
		_put("Right", "mouse", bench * _at(0.36, top, 0.13, -8.0))
	var shelf := _placed("WallShelf/Shelf")
	var router := shelf * _at(0.22, 0.025, 0.115, -4.0)
	var switch := shelf * _at(-0.2, 0.025, 0.13, 3.0)
	_put("Right", "net_router", router)
	_put("Right", "net_switch", switch)
	_print("Right", shelf * _at(0.22, 0.0125, 0.2502), Vector2(0.16, 0.0293), Prints.tag(4), 0.001, "white")
	_print("Right", shelf * _at(-0.2, 0.0125, 0.2502), Vector2(0.16, 0.0293), Prints.tag(5), 0.001, "white")
	# Every cable on the whiteboard is here: both PCs, your desk and the router.
	var port := func(n: int, out: float) -> Vector3: return switch * Vector3(-0.047 + 0.014 * (n - 1), 0.0107, 0.0505 + out)
	var wall := RIGHT - 0.012
	for i in 2:
		var tower := _at(RIGHT - 0.4, 0, BENCHES[i], -90.0) * _at(-0.52, BENCH_TOP, -0.08, 8.0)
		var lan: Vector3 = tower * Vector3(0.06, 0.363, -0.225)
		var side := -0.475 if i == 0 else 0.475
		var last: Array = [port.call(2 + i, 0.055), port.call(2 + i, 0.0)]
		var climb := [lan, Vector3(wall, lan.y + 0.05, lan.z)] + ([] if i == 0 else [Vector3(wall, 1.42, lan.z - 0.1), Vector3(wall, 1.44, side + 0.08)])
		_cable("Right", climb + [Vector3(wall, 1.52, side), Vector3(wall - 0.05, 1.565, side * 0.96), Vector3(3.40, 1.545, side * (0.86 if i == 0 else 0.2))] + last, 0.003, "blue_cable")
	_cable("Right", [Vector3(wall, 0.32, -1.17), Vector3(wall, 1.0, -1.16), Vector3(wall, 1.55, -1.08), Vector3(wall, 1.62, -0.7), Vector3(3.52, 1.57, -0.43), Vector3(3.40, 1.545, -0.36), port.call(1, 0.06), port.call(1, 0.0)], 0.003, "blue_cable")
	_cable("Right", [port.call(8, 0.0), port.call(8, 0.05), Vector3(3.40, 1.53, 0.02), Vector3(3.5, 1.53, 0.05), Vector3(3.565, 1.535, 0.12), router * Vector3(0.0605, 0.02, -0.1), router * Vector3(0.0605, 0.015, -0.0685)], 0.003, "grey_cable")

	var board := _on_wall("right", 1.62, 2.0)
	var size := Vector2(1.8, 1.0)
	_print("Right", board, size, Prints.region("whiteboard"), 0.012, "white")
	for side in [-1, 1]:
		_box("Right", board * _at(side * (size.x / 2.0 + 0.008), 0, 0.01), Vector3(0.024, size.y + 0.04, 0.026), "metal")
		_box("Right", board * _at(0, side * (size.y / 2.0 + 0.008), 0.01), Vector3(size.x + 0.04, 0.024, 0.026), "metal")
	_box("Right", board * _at(0, -size.y / 2.0 - 0.022, 0.05), Vector3(0.7, 0.012, 0.075), "metal")
	for i in 4:
		var color: String = ["marker_navy", "azure", "marker_green", "red"][i]
		var pen := board * _at(-0.27 + i * 0.1, -size.y / 2.0 - 0.009, 0.05 + (i % 2) * 0.012, [4, -7, 2, 10][i])
		_box("Right", pen, Vector3(0.075, 0.014, 0.014), "paper")
		_box("Right", pen * _at(0.052, 0, 0), Vector3(0.036, 0.0155, 0.0155), color)
	_box("Right", board * _at(0.22, -size.y / 2.0 - 0.001, 0.05, 6), Vector3(0.12, 0.03, 0.045), "dark")
	for i in 2:
		_print("Right", _on_wall("right", 0.03 + 2.34 * i, 2.71), Vector2(2.34, 0.18), Prints.region("strip_a" if i == 0 else "strip_b"), 0.003, "navy")


## Behind the player and to the left: the way out, Wi-Fi, boxes, two posters.
func _far_walls() -> void:
	_framed("Far", _on_wall("front", 1.75, 1.6), Vector2(0.75, 1.0), "safety")
	_framed("Far", _on_wall("left", 1.95, 1.6), Vector2(0.75, 1.0), "bits")
	_print("Far", _on_wall("front", 0.0, 2.36), Vector2(0.3, 0.1375), Prints.region("exit"), 0.03, "white", "", 0.9)
	_put("Far", "wifi_ap", _on_wall("front", -1.25, 2.55) * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0, 0.004)))
	for box in [[3.2, 0.0, 3.15, 4.0], [2.82, 0.0, 3.22, -7.0], [3.02, 0.568, 3.2, -3.0]]:
		var at := _at(box[0], box[1], box[2], box[3] + 180.0)
		_put("Far", "shipping_box", at)
		_box("Far", at * _at(0, 0.5685, 0), Vector3(0.05, 0.001, 0.534), "tape")
		_box("Far", at * _at(0, 0.53, 0.2668), Vector3(0.05, 0.078, 0.001), "tape")
		_print("Far", at * _at(-0.03, 0.27, 0.267), Vector2(0.21, 0.14), Prints.region("box"), 0.001)
	_ewaste_bin()


## An open bin for old parts, with a few in it.
func _ewaste_bin() -> void:
	var bin := _at(-3.2, 0, 3.22, 168.0)
	var size := Vector3(0.56, 0.6, 0.42)
	for side in [-1, 1]:
		_box("Far", bin * _at(side * (size.x / 2.0 - 0.008), size.y / 2.0, 0), Vector3(0.016, size.y, size.z), "bin_green")
		_box("Far", bin * _at(0, size.y / 2.0, side * (size.z / 2.0 - 0.008)), Vector3(size.x, size.y, 0.016), "bin_green")
		_box("Far", bin * _at(side * size.x / 2.0, size.y - 0.015, 0), Vector3(0.03, 0.03, size.z + 0.04), "bin_rim")
		_box("Far", bin * _at(0, size.y - 0.015, side * size.z / 2.0), Vector3(size.x + 0.03, 0.03, 0.03), "bin_rim")
	_box("Far", bin * _at(0, 0.43, 0), Vector3(size.x - 0.03, 0.01, size.z - 0.03), "dark")
	_put("Far", "ocs_keyboard", bin * Transform3D(Basis.from_euler(Vector3(0.25, 0.3, 1.05)), Vector3(-0.08, 0.60, -0.08)))
	_put("Far", "net_switch", bin * Transform3D(Basis.from_euler(Vector3(0.5, 0.5, -0.3)), Vector3(0.12, 0.46, 0.06)))
	_put("Far", "gpu_mid", bin * Transform3D(Basis.from_euler(Vector3(-0.35, 0.2, 0.5)), Vector3(0.1, 0.48, -0.1)))
	_print("Far", bin * _at(0, 0.3, size.z / 2.0), Vector2(0.46, 0.219), Prints.region("ewaste"), 0.001, "bin_green")


## A soft shadow on the floor under things, or on the wall under what hangs
## there. Nothing here casts a real one, and without any they look pasted on.
func _shadow(at: Transform3D, size: Vector2, soft: float, dark: float) -> void:
	var start: int = _shade.points.size()
	var half := size / 2.0
	var edge := half + Vector2.ONE * soft
	for corner in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var p: Vector2 = corner * edge
		_shade.points.append(at * Vector3(p.x, p.y, 0))
		_shade.uvs.append(p)
		_shade.halves.append(half)
		_shade.colors.append(Color(soft, dark, 0))
	for i in [0, 1, 2, 0, 2, 3]:
		_shade.corners.append(start + i)


func _shadows() -> void:
	var floor := func(x: float, z: float, y := 0.002, turn := 0.0) -> Transform3D:
		return _at(x, y, z, turn) * Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3.ZERO)
	_shadow(floor.call(3.03, 3.18), Vector2(0.62, 0.5), 0.16, 0.42)
	_shadow(floor.call(-3.2, 3.22, 0.002, 168.0), Vector2(0.52, 0.38), 0.14, 0.42)
	for z in BENCHES:
		_shadow(floor.call(RIGHT - 0.35, z), Vector2(0.3, 1.2), 0.32, 0.26)
		for foot in [-0.69, 0.69]:
			_shadow(floor.call(RIGHT - 0.4, z + foot), Vector2(0.66, 0.03), 0.06, 0.34)
	var rack := _placed("RackCorner/ServerRack").origin
	_shadow(floor.call(rack.x, rack.z - 0.3, 0.0062), Vector2(0.44, 0.52), 0.16, 0.34)
	var shelf := _placed("PartsShelf/Shelf").origin
	_shadow(floor.call(shelf.x, shelf.z), Vector2(1.1, 0.24), 0.12, 0.3)
	# On the walls: a little down and to the right, away from the window.
	for thing in [["back", 0.32, 1.86, 1.3, 0.8], ["right", 1.62, 2.0, 1.84, 1.04], ["front", 1.75, 1.6, 0.75, 1.0], ["left", 1.95, 1.6, 0.75, 1.0]]:
		_shadow(_on_wall(thing[0], thing[1], thing[2]) * _at(0.008, -0.014, 0.002), Vector2(thing[3], thing[4]) - Vector2.ONE * 0.02, 0.035, 0.30)


func _save_meshes() -> void:
	var top := Node3D.new()
	top.name = "Meshes"
	top.set_meta("made_from", LabExtras.fingerprint())
	var total := 0
	for id in _batches:
		var batch: Dictionary = _batches[id]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = batch.points
		arrays[Mesh.ARRAY_NORMAL] = batch.normals
		arrays[Mesh.ARRAY_TEX_UV] = batch.uvs
		arrays[Mesh.ARRAY_COLOR] = batch.colors
		arrays[Mesh.ARRAY_INDEX] = batch.corners
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var node := MeshInstance3D.new()
		node.name = id
		node.mesh = mesh
		node.set_meta("boxes", batch.boxes)
		top.add_child(node)
		node.owner = top
		total += batch.corners.size() / 3
		print("%s: %d triangles" % [id, batch.corners.size() / 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _shade.points
	arrays[Mesh.ARRAY_TEX_UV] = _shade.uvs
	arrays[Mesh.ARRAY_TEX_UV2] = _shade.halves
	arrays[Mesh.ARRAY_COLOR] = _shade.colors
	arrays[Mesh.ARRAY_INDEX] = _shade.corners
	var shadows := MeshInstance3D.new()
	shadows.name = "Shadows"
	shadows.mesh = ArrayMesh.new()
	shadows.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	top.add_child(shadows)
	shadows.owner = top
	var scene := PackedScene.new()
	scene.pack(top)
	ResourceSaver.save(scene, OUT + "lab_extras.scn", ResourceSaver.FLAG_COMPRESS)
	print("saved %slab_extras.scn: %d meshes, %d triangles" % [OUT, _batches.size(), total])
	top.free()
