extends Node3D
## Draws what's on Open World's desk in few draw calls, for the Quest. A busy
## desk is a hundred small meshes, and each costs a draw call, two with its
## shadow. The items keep all their nodes where scripts look for them (a port's
## Light, a cable's Wire, a card's fans). What this draws in their place is
## taken off the cameras' layers (`layers` 0), never hidden: `visible` still
## says whether it's there.
##
## - Plain-colored small things (wires, link lights, port rims, LEDs, hoses)
##   are one mesh together.
## - A model's pieces that share a picture and don't move here (a case's panels
##   and screws, a radiator, fans that aren't turning) are one mesh. The import
##   joins what never moves in any mission; this joins the rest.
## - The same mesh on the desk more than once (two PCs, four memory sticks) is
##   drawn once for all of them: a full desk costs what its different things do.
## - What's in a case casts no shadow: it's in the case's own.
##
## open_world.gd calls work_out() after every change. In between only moves
## are followed, once a frame, after everything has moved.

const WorldItem := preload("res://scripts/open_world/world_item.gd")
const WorldPower := preload("res://scripts/open_world/world_power.gd")
const GrabbablePart := preload("res://scripts/grabbable_part.gd")
const FanSpin := preload("res://scripts/parts/fan_spin.gd")
const Room := preload("res://scripts/room.gd")
const SMALL_SHADER := preload("res://scripts/open_world/small_things.gdshader")

## An item's joined pieces, a child of the item ("Joined0").
const JOINED := "Joined"
## These come off a board while a drive is in it.
const COMES_OFF := ["*_m2_heatsink_*"]
## These have a picture of their own at times: a monitor's.
const HAS_A_PICTURE := ["*_screen"]
## A joined mesh gets a coarser version only where that leaves less than this
## much of the one before.
const LOD_LEAVES := 0.8

## What there is to know about each item (or a cable's plug), worked out once:
## {item: {apart (the pieces that move or come off), alone (glass, screens),
## groups ([{pieces, casts, key}] that can be joined), plain, small}}.
var _known := {}
var _items: Array = []

## The most points of joined meshes that are kept with nothing using them. About
## 40 bytes each.
const KEEP_POINTS := 250000

## Joined meshes for the pieces they're made of, the one used last at the end.
## They're kept while Open World is open, up to KEEP_POINTS, so only the first
## of a model costs the joining. One that's not in use has no material, or it
## would keep the model's pictures in memory. And those still to be made:
## a bit every frame, so putting a thing on the desk doesn't freeze the picture.
## Until then the pieces are drawn as they are.
var _joined := {}
var _to_join: Array[Dictionary] = []

## The points of the small things' meshes: {_id of the mesh: [points, normals, corners]}.
var _shapes := {}
var _small: MeshInstance3D
## What's in the small mesh now, and its corners and colors.
var _in_small: Array = []
var _small_arrays := []

## What's drawn once for several: {[mesh, casts]: MultiMeshInstance3D}, and
## [the piece, its MultiMesh, its number in it, where it was] for each piece.
var _repeats := {}
var _repeated: Array[Array] = []


func _ready() -> void:
	process_priority = 100  # after the hands, the fans and the wires
	_small = MeshInstance3D.new()
	_small.name = "SmallThings"
	_small.set_meta(Room.DRAWS_FOR_OTHERS, true)
	_small.mesh = ArrayMesh.new()
	var paint := ShaderMaterial.new()
	paint.shader = SMALL_SHADER
	_small.material_override = paint
	_small.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_small)


# ---------------------------------------------------------------- what's drawn how

## Works out again how each thing on the desk is drawn.
func work_out(items: Array) -> void:
	_items = items
	var units := []
	var small := []
	var here := {}
	for item: Node3D in items:
		for part in (item.get_meta("ends") if item.has_meta("ends") else [item]):
			here[part] = true
			_add_units(part, units, small)
		if item.has_meta("ends"):
			small.append(_wire_of(item))
	for part in _known.keys():
		if not here.has(part):
			_known.erase(part)
	_drop_unused_joins()
	_draw_units(units)
	_fill_small(small)


## An item that got other pieces (hoses in a case), or whose fans turn now, is
## looked at afresh.
func forget(item: Node3D) -> void:
	_known.erase(item)


## True while something is still drawn piece by piece.
func is_joining() -> bool:
	return not _to_join.is_empty()


## What a part is drawn with goes in `units` ([node, mesh, casts]), its small
## plain pieces in `small`.
func _add_units(part: Node3D, units: Array, small: Array) -> void:
	var known := _know(part)
	var in_case := _is_in_case(part)
	for piece in known.alone:
		_draw_itself(piece[0], piece[1] and not in_case)
	for piece in known.apart:
		if piece[0].visible:
			units.append([piece[0], piece[0].mesh, piece[1] and not in_case])
	for group in known.groups:
		var casts: bool = group.casts and not in_case
		if group.node:
			group.node.visible = _joined.has(group.key)
		if group.node and group.node.visible:
			group.node.mesh = _joined[group.key]
			group.node.mesh.surface_set_material(0, group.paint)
			units.append([group.node, group.node.mesh, casts])
			for piece in group.pieces:
				_give_up(piece[0])
		else:
			for piece in group.pieces:
				units.append([piece[0], piece[0].mesh, piece[1] and not in_case])
	if known.small:
		_paint_small(known)
		small.append(known.small)


func _know(part: Node3D) -> Dictionary:
	if _known.has(part):
		return _known[part]
	var known := {"apart": [], "alone": [], "groups": [], "plain": [], "small": null}
	var groups := {}
	# Fans that never had power are one with their card.
	var spin := part.get_node_or_null("Mesh/" + FanSpin.NODE_NAME)
	var turning: Array = spin.fans.map(func(fan) -> MeshInstance3D: return fan.mesh) if spin else []
	for piece: MeshInstance3D in _pieces(part):
		var paint: Material = piece.get_active_material(0)
		var solid: bool = paint is StandardMaterial3D and paint.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED \
			and piece.mesh.get_surface_count() == 1
		if not piece.has_meta("casts"):  # some models say so themselves
			piece.set_meta("casts", piece.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		var row := [piece, piece.get_meta("casts") and Room.casts_worth_drawing(piece)]
		if not solid or _is(piece, HAS_A_PICTURE):
			known.alone.append(row)
		elif _is_plain(paint):
			known.plain.append(piece)
			_give_up(piece)
		elif piece.material_override or piece.get_surface_override_material(0):
			known.alone.append(row)
		elif _is(piece, COMES_OFF) or piece in turning:
			known.apart.append(row)
		else:
			if not groups.has(paint):
				groups[paint] = []
			groups[paint].append(row)
	for paint in groups:
		known.groups.append(_group(part, groups[paint], known.groups.size()))
	# Joined meshes from before have nothing to show now: a card's fans that have
	# started turning leave its group with one piece, which is drawn as it is.
	var in_use: Array = known.groups.map(func(group) -> Node: return group.node)
	for node in part.get_children():
		if String(node.name).begins_with(JOINED) and not node in in_use:
			node.visible = false
	if not known.plain.is_empty():
		known.small = _small_of(part, known.plain)
	_known[part] = known
	return known


## A part's own meshes that are there to see, not those of what's plugged into it.
func _pieces(part: Node3D) -> Array:
	var out := []
	var waiting := part.get_children()
	while not waiting.is_empty():
		var node: Node = waiting.pop_front()
		if node is GrabbablePart:
			continue
		if node is MeshInstance3D and node.mesh and not node.has_meta(Room.DRAWS_FOR_OTHERS) \
				and (node.is_visible_in_tree() or _is(node, COMES_OFF)):
			out.append(node)
		waiting.append_array(node.get_children())
	return out


static func _is(piece: Node, patterns: Array) -> bool:
	return patterns.any(func(pattern: String) -> bool: return String(piece.name).match(pattern))


static func _is_plain(paint: StandardMaterial3D) -> bool:
	return paint.albedo_texture == null and paint.normal_texture == null and paint.metallic == 0.0


static func _is_in_case(part: Node3D) -> bool:
	var at: Node = part
	while at is GrabbablePart and at.is_installed:
		at = WorldPower.owner_of(at.installed_zone)
	return at != part and at is GrabbablePart and at.part_type == &"case"


func _draw_itself(piece: MeshInstance3D, casts: bool) -> void:
	piece.layers = 1
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Something else draws this piece.
func _give_up(piece: MeshInstance3D) -> void:
	piece.layers = 0
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ---------------------------------------------------------------- pieces that are one mesh

## Pieces of `part` that share a material. More than one are joined, soon.
func _group(part: Node3D, rows: Array, number: int) -> Dictionary:
	var out := {"pieces": rows, "casts": rows.any(func(row) -> bool: return row[1]), "node": null, "key": null, "paint": rows[0][0].get_active_material(0)}
	if rows.size() < 2:
		return out
	var node := part.get_node_or_null("%s%d" % [JOINED, number]) as MeshInstance3D
	if node == null:
		node = MeshInstance3D.new()
		node.name = "%s%d" % [JOINED, number]
		node.set_meta(Room.DRAWS_FOR_OTHERS, true)
		part.add_child(node)
	out.node = node
	# The same model again, with its pieces in the same places, is the same mesh.
	var places := rows.map(func(row) -> Transform3D: return WorldItem.relative(row[0], part))
	out.key = rows.map(func(row) -> String: return _id(row[0].mesh)) + places.map(func(at) -> Array:
		return [at.origin.snappedf(0.0001), at.basis.x.snappedf(0.001), at.basis.y.snappedf(0.001)])
	if not _joined.has(out.key) and not _to_join.any(func(job) -> bool: return job.key == out.key):
		_to_join.append({"key": out.key, "pieces": rows.map(func(row) -> Mesh: return row[0].mesh),
			"places": places, "next": 0, "has_points": false, "tool": SurfaceTool.new(), "levels": [], "start": 0, "corners": 0})
	return out


## What a mesh is called when it isn't held on to: with it go its pictures.
static func _id(mesh: Mesh) -> String:
	return mesh.resource_path if mesh.resource_path != "" else str(mesh.get_instance_id())


## How many points the joined meshes have, those in use too.
func kept_points() -> int:
	return _joined.values().reduce(func(sum: int, mesh: ArrayMesh) -> int: return sum + mesh.surface_get_array_len(0), 0)


## Lets go of what isn't used: the pictures at once, the longest unused meshes
## when there are too many.
func _drop_unused_joins() -> void:
	var used := {}
	for part in _known:
		for group in _known[part].groups:
			if group.key:
				used[group.key] = true
	_to_join = _to_join.filter(func(job) -> bool: return used.has(job.key))
	var points := 0
	for key in used:
		if _joined.has(key):
			var mesh: ArrayMesh = _joined[key]
			_joined.erase(key)
			_joined[key] = mesh
	for key in _joined.keys():
		if not used.has(key):
			_joined[key].surface_set_material(0, null)
			points += _joined[key].surface_get_array_len(0)
	for key in _joined.keys():
		if points <= KEEP_POINTS:
			break
		if not used.has(key):
			points -= _joined[key].surface_get_array_len(0)
			_joined.erase(key)


## Does a little more of the next join, and says whether a mesh was finished.
## A piece takes two frames: its points, then its coarser versions, each with the
## distance (as the engine counts it) from which it's good enough.
func _join_next() -> bool:
	var job := _to_join[0]
	if job.next == job.pieces.size():
		_to_join.pop_front()
		_joined[job.key] = _joined_mesh(job)
		return true
	var mesh: Mesh = job.pieces[job.next]
	var at: Transform3D = job.places[job.next]
	if not job.has_points:
		job.tool.append_from(mesh, 0, at)
		job.has_points = true
		return false
	var surface := RenderingServer.mesh_get_surface(mesh.get_rid(), 0)
	var levels := []
	var last: int = surface.index_count
	for lod in surface.get("lods", []):
		var corners := _corners(lod.index_data, surface.vertex_count, job.start, last * LOD_LEAVES)
		if not corners.is_empty():
			levels.append([lod.edge_length * at.basis.get_scale().x, corners])
			last = corners.size()
	job.levels.append([job.corners, job.corners + surface.index_count, levels])
	job.corners += surface.index_count
	job.start += surface.vertex_count
	job.next += 1
	job.has_points = false
	return false


## A LOD's corners, moved on by `start`, or none when there are `most` or more.
static func _corners(data: PackedByteArray, points: int, start: int, most: float) -> PackedInt32Array:
	var wide := points > 65536
	var out := PackedInt32Array()
	var count := data.size() / (4 if wide else 2)
	if count >= most:
		return out
	out.resize(count)
	for i in count:
		out[i] = (data.decode_u32(i * 4) if wide else data.decode_u16(i * 2)) + start
	return out


## The mesh of a finished job. It gets coarser with distance as its pieces did:
## at each distance every piece has the triangles it would have on its own.
static func _joined_mesh(job: Dictionary) -> ArrayMesh:
	var arrays: Array = job.tool.commit_to_arrays()
	var all: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var steps := {}
	for row in job.levels:
		for level in row[2]:
			steps[level[0]] = true
	var distances := steps.keys()
	distances.sort()
	var lods := {}
	var last := all.size()
	for far in distances:
		var corners := PackedInt32Array()
		for row in job.levels:
			var good := row[2].filter(func(level) -> bool: return level[0] <= far) as Array
			corners.append_array(good[-1][1] if not good.is_empty() else all.slice(row[0], row[1]))
		if corners.size() < last * LOD_LEAVES:
			lods[far] = corners
			last = corners.size()
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)
	return out


# ---------------------------------------------------------------- the same mesh again

func _draw_units(units: Array) -> void:
	var groups := {}
	for unit in units:
		var key := [unit[1], unit[2]]
		if groups.has(key):
			groups[key].append(unit[0])
		else:
			groups[key] = [unit[0]]
	_repeated.clear()
	for key in _repeats.keys():
		if groups.get(key, []).size() < 2:
			_repeats[key].queue_free()
			_repeats.erase(key)
	for key in groups:
		var pieces: Array = groups[key]
		if pieces.size() < 2:
			_draw_itself(pieces[0], key[1])
			continue
		if not _repeats.has(key):
			_repeats[key] = _repeat(key[0], key[1])
		var all: MultiMesh = _repeats[key].multimesh
		if all.instance_count != pieces.size():
			all.instance_count = pieces.size()
		for i in pieces.size():
			_give_up(pieces[i])
			var at: Transform3D = pieces[i].global_transform
			all.set_instance_transform(i, at)
			_repeated.append([pieces[i], all, i, at])


func _repeat(mesh: Mesh, casts: bool) -> MultiMeshInstance3D:
	var out := MultiMeshInstance3D.new()
	out.multimesh = MultiMesh.new()
	out.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	out.multimesh.mesh = mesh
	out.set_meta(Room.DRAWS_FOR_OTHERS, true)
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(out)
	return out


# ---------------------------------------------------------------- small plain things

## A part's plain pieces as one shape in its own space: {of (the part), at
## (where it was), points, normals, corners, colors, shares, looks (what they
## were painted with)}.
func _small_of(part: Node3D, pieces: Array) -> Dictionary:
	var out := {"of": part, "at": null, "points": PackedVector3Array(), "normals": PackedVector3Array(), "corners": PackedInt32Array(), "looks": []}
	for piece in pieces:
		var shape := _shape(piece.mesh)
		var at := WorldItem.relative(piece, part)
		var start: int = out.points.size()
		out.points.append_array(at * (shape[0] as PackedVector3Array))
		out.normals.append_array(Transform3D(at.basis.inverse().transposed(), Vector3.ZERO) * (shape[1] as PackedVector3Array))
		for corner: int in shape[2]:
			out.corners.append(start + corner)
	return out


## Paints them as they are now: a link light comes on, an LED goes off.
func _paint_small(known: Dictionary) -> void:
	var looks: Array = known.plain.map(func(piece) -> Array: return _look(piece.get_active_material(0)))
	if looks == known.small.looks:
		return
	known.small.looks = looks
	known.small.colors = PackedColorArray()
	known.small.shares = PackedVector2Array()
	for i in looks.size():
		_paint(known.small, looks[i], _shape(known.plain[i].mesh)[0].size())


## A cable's wire: cable.gd bends it, and hands over its points.
func _wire_of(cable: Node3D) -> Dictionary:
	if not cable.has_meta("small"):
		cable.lend_wire()
		var out := {"of": cable, "at": null, "corners": cable.wire_corners(), "looks": [], "colors": PackedColorArray(), "shares": PackedVector2Array()}
		_paint(out, _look(cable.wire.get_active_material(0) if cable.wire.material_override == null else cable.wire.material_override), cable.wire_points.size())
		cable.set_meta("small", out)
	return cable.get_meta("small")


## [its color, with how rough it is in alpha; how much of that is paint and how
## much is glow], as small_things.gdshader takes them.
static func _look(paint: StandardMaterial3D) -> Array:
	var share := Vector2(1.0, paint.emission_energy_multiplier if paint.emission_enabled else 0.0)
	if paint.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		share = Vector2(0.0, 1.0)
	return [Color(paint.albedo_color, paint.roughness), share]


static func _paint(small: Dictionary, look: Array, count: int) -> void:
	var colors := PackedColorArray()
	colors.resize(count)
	colors.fill(look[0])
	small.colors.append_array(colors)
	var shares := PackedVector2Array()
	shares.resize(count)
	shares.fill(look[1])
	small.shares.append_array(shares)


func _shape(mesh: Mesh) -> Array:
	var id := _id(mesh)
	if not _shapes.has(id):
		var arrays: Array = mesh.get_mesh_arrays() if mesh is PrimitiveMesh else mesh.surface_get_arrays(0)
		var corners = arrays[Mesh.ARRAY_INDEX]
		if corners == null:
			corners = PackedInt32Array(range(arrays[Mesh.ARRAY_VERTEX].size()))
		_shapes[id] = [arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], corners]
	return _shapes[id]


func _fill_small(small: Array) -> void:
	_in_small = small
	_small_arrays = []
	_small_arrays.resize(Mesh.ARRAY_MAX)
	var corners := PackedInt32Array()
	var colors := PackedColorArray()
	var shares := PackedVector2Array()
	for thing in small:
		var start := colors.size()
		if thing.get("start", -1) != start:
			thing.start = start
			thing.corners_there = PackedInt32Array(Array(thing.corners).map(func(corner: int) -> int: return start + corner))
		corners.append_array(thing.corners_there)
		colors.append_array(thing.colors)
		shares.append_array(thing.shares)
	_small_arrays[Mesh.ARRAY_INDEX] = corners
	_small_arrays[Mesh.ARRAY_COLOR] = colors
	_small_arrays[Mesh.ARRAY_TEX_UV] = shares
	_follow_small(true)


# ---------------------------------------------------------------- moves

func _process(_delta: float) -> void:
	if not _to_join.is_empty() and _join_next():
		work_out(_items.filter(func(item) -> bool: return is_instance_valid(item) and item.is_inside_tree()))
	for row in _repeated:
		if not is_instance_valid(row[0]) or not row[0].is_inside_tree():
			continue
		var at: Transform3D = row[0].global_transform
		if at != row[3]:
			row[3] = at
			row[1].set_instance_transform(row[2], at)
	_follow_small(false)


## Draws the small things again if any of them moved.
func _follow_small(changed: bool) -> void:
	for thing in _in_small:
		var of = thing.of
		if not is_instance_valid(of) or not of.is_inside_tree():
			continue
		if "wire_drawn" in of:
			if thing.at != of.wire_drawn:
				thing.at = of.wire_drawn
				thing.points_now = of.wire_points
				thing.normals_now = of.wire_normals
				changed = true
		elif thing.at != of.global_transform:
			thing.at = of.global_transform
			thing.points_now = of.global_transform * (thing.points as PackedVector3Array)
			thing.normals_now = Transform3D(of.global_basis, Vector3.ZERO) * (thing.normals as PackedVector3Array)
			changed = true
	if not changed:
		return
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for thing in _in_small:
		points.append_array(thing.points_now)
		normals.append_array(thing.normals_now)
	var mesh := _small.mesh as ArrayMesh
	mesh.clear_surfaces()
	if points.is_empty():
		return
	_small_arrays[Mesh.ARRAY_VERTEX] = points
	_small_arrays[Mesh.ARRAY_NORMAL] = normals
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _small_arrays)
