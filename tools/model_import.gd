@tool
extends EditorScenePostImport
## Runs on every model as Godot imports it (project.godot, [importer_defaults]),
## so a fresh clone gets light models from its first import with nothing to
## set by hand:
##
## - Textures are VRAM compressed: S3TC on a laptop, ETC2 on the Quest. They
##   take about a quarter of the memory and load several times faster. Pale
##   base colours use the high quality formats (BPTC, ASTC), because the small
##   ones leave a faint green or pink tint on big light surfaces. So do the
##   models in BIG_AND_DARK, whose black panels turned green.
## - Normal maps that are one flat colour are taken off their materials.
## - Pieces that share a material and never move on their own become one mesh,
##   so a PC tower is 2 draw calls and not 18. The joined mesh has the name of
##   its biggest piece. Pieces a script or scene moves, hides or lights stay
##   separate: add their name to KEEP.
## - The rear fan of a PC case comes out of the piece that holds all its fans,
##   so it can turn (ROTORS), and every fan gets its hub written down, so it
##   turns round its own middle (scripts/parts/fan_spin.gd).
##
## Pictures in ui/ don't go through here: they stay lossless and sharp.
## A model imported before this script keeps its old settings until its
## `.import` files are deleted (SETUP.md says how).

## The pieces that stay their own mesh, by name.
const KEEP := [
	"*_end_a", "*_end_b",  # cable plugs, moved apart (scripts/parts/cable.gd)
	"*_m2_heatsink_*", "Cube_027_MATb_0",  # come off when a drive goes in
	"ocs_monitor_screen", "*_window_glass", "case_panel_left", "pc_tower_panel_left",  # their own material
	"case_panel_right", "case_panel_screws", "*_fan_plug",  # come off or hang loose
	"tool_multimeter_lcd",  # the reading is placed on it
	"desk_top", "desk_base", "desk_riser", "tool_rack_brackets",  # moved or hidden
	"*_fan", "*_fan_1", "*_fan_2", "*_fan_rotor", "*_fan_rear", "*_radiator", "*_tubes", "*_tube_fittings", "*_fans", "*_fan_rotors",  # can turn or move
	"*_led", "*_leds", "*_lightbar",  # can light up
]
## These have a "_fans" piece that is several fixed fans in one: nothing turns it.
const KEEP_NOT := ["case_fans", "pc_tower_fans", "rig_frame_fans"]
## The fan at the back of a case is the one a player sees: its blades and hub
## become a piece of their own, with this name. Its frame stays, and so do the
## front fans, which nobody sees turning behind the front panel.
const ROTORS := {"case_fans": "case_fan_rear", "pc_tower_fans": "pc_tower_fan_rear"}
## Every channel of a flat normal map stays within this many levels of 255.
const FLAT := 4
## A base colour is pale when this share of it is brighter than PALE_LIGHT.
const PALE_SHARE := 0.25
const PALE_LIGHT := 0.6
## Black models with big flat panels, by the start of their textures' names. The
## high quality format takes twice the memory, so small dark parts do without.
const BIG_AND_DARK := ["case_", "pc_tower_", "ocs_monitor_", "server_rack_"]
## The most pixels across for normal, roughness and metal maps. Only the
## motherboards' are bigger, and their detail is in the base colour.
const DETAIL_SIZE := 1024
## The normal angles (degrees) Godot's own importer makes LODs with.
const LOD_MERGE := 20.0
const LOD_SPLIT := 25.0

const DETAIL_MAPS := [BaseMaterial3D.TEXTURE_METALLIC, BaseMaterial3D.TEXTURE_ROUGHNESS,
	BaseMaterial3D.TEXTURE_AMBIENT_OCCLUSION, BaseMaterial3D.TEXTURE_ORM]

var _textures := EditorImportPlugin.new()


func _post_import(scene: Node) -> Object:
	var materials := {}
	for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		for i in node.mesh.get_surface_count():
			if node.mesh.surface_get_material(i) is BaseMaterial3D:
				materials[node.mesh.surface_get_material(i)] = true
	for material: BaseMaterial3D in materials:
		_light_textures(material)
	for piece in ROTORS:
		_take_out_rotor(scene.find_child(piece, true, false) as MeshInstance3D, ROTORS[piece])
	_merge_pieces(scene)
	for node: MeshInstance3D in scene.find_children("*_fan*", "MeshInstance3D", true, false):
		if is_kept(node.name):
			node.set_meta("hub", _hub(node.mesh))
	return scene


# --- Textures -------------------------------------------------------------------
func _light_textures(material: BaseMaterial3D) -> void:
	var normal := material.normal_texture
	if normal and _is_flat(normal):
		material.normal_texture = null
		material.normal_enabled = false
		# The picture still ships with the model's folder, so make it tiny.
		_import(normal, {"process/size_limit": 4})
	elif normal:
		_import(normal, {"compress/normal_map": 1, "process/size_limit": _limit(normal)})
	for map in DETAIL_MAPS:
		if material.get_texture(map):
			_import(material.get_texture(map), {"process/size_limit": _limit(material.get_texture(map))})
	if material.emission_texture:
		_import(material.emission_texture, {})
	if material.albedo_texture:
		_import(material.albedo_texture, {"compress/high_quality": _is_big_and_dark(material.albedo_texture) or _is_pale(material.albedo_texture)})


## Imports a model's picture again with `options`, unless it already has them.
func _import(texture: Texture2D, options: Dictionary) -> void:
	var path := texture.resource_path
	if not path.begins_with("res://") or path.contains("::"):
		return  # not a file of its own
	var wanted := {
		"compress/mode": 2, "compress/high_quality": false, "compress/normal_map": 2, "mipmaps/generate": true,
		"roughness/mode": 1, "process/size_limit": 0, "detect_3d/compress_to": 0,
	}
	wanted.merge(options, true)
	var now := ConfigFile.new()
	now.load(path + ".import")
	if wanted.keys().all(func(key: String) -> bool: return now.get_value("params", key, null) == wanted[key]):
		return
	# The glTF importer's note of which picture this is: without it, a new
	# version of the model wouldn't replace the picture.
	var source = now.get_value("remap", "generator_parameters", null)
	var error := _textures.append_import_external_resource(path, wanted, "", source)
	if error != OK:
		push_error("%s: its texture %s didn't import again (%s)" % [get_source_file(), path, error_string(error)])


static func _pixels(texture: Texture2D) -> Image:
	return Image.load_from_file(ProjectSettings.globalize_path(texture.resource_path))


static func _limit(texture: Texture2D) -> int:
	return DETAIL_SIZE if maxi(texture.get_width(), texture.get_height()) > DETAIL_SIZE else 0


static func _is_flat(texture: Texture2D) -> bool:
	var image := _pixels(texture)
	if image == null:
		return false
	image.convert(Image.FORMAT_RGB8)
	var data := image.get_data()
	for channel in 3:
		var low := 255
		var high := 0
		for i in range(channel, data.size(), 3 * 3):
			low = mini(low, data[i])
			high = maxi(high, data[i])
			if high - low > FLAT:
				return false
	return true


static func _is_big_and_dark(texture: Texture2D) -> bool:
	var file := texture.resource_path.get_file()
	return BIG_AND_DARK.any(func(start: String) -> bool: return file.begins_with(start))


static func _is_pale(texture: Texture2D) -> bool:
	var image := _pixels(texture)
	if image == null:
		return false
	var bright := 0
	for y in 64:
		for x in 64:
			if image.get_pixel(x * image.get_width() / 64, y * image.get_height() / 64).get_luminance() > PALE_LIGHT:
				bright += 1
	return bright >= PALE_SHARE * 64 * 64


# --- Pieces ---------------------------------------------------------------------
func _merge_pieces(scene: Node) -> void:
	var groups := {}
	for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if _stays(node):
			continue
		var anchor := _anchor(node, scene)
		if anchor == null:
			continue
		var key := [anchor, node.mesh.surface_get_material(0)]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(node)
	for key in groups:
		if groups[key].size() > 1:
			_merge(scene, key[0], key[1], groups[key])


static func _stays(node: MeshInstance3D) -> bool:
	return is_kept(node.name) or not node.visible or node.skin != null or node.get_child_count() > 0 \
		or node.mesh.get_surface_count() != 1 or node.mesh.surface_get_primitive_type(0) != Mesh.PRIMITIVE_TRIANGLES


static func is_kept(piece: String) -> bool:
	return not KEEP_NOT.has(piece) and KEEP.any(func(pattern: String) -> bool: return piece.match(pattern))


## What a piece moves with: the closest piece above it that stays, or the
## model's root. Null for a piece on a skeleton.
static func _anchor(node: Node3D, scene: Node) -> Node3D:
	var at := node.get_parent()
	while at != scene:
		if at is Skeleton3D or at is BoneAttachment3D:
			return null
		if at is MeshInstance3D or is_kept(at.name):
			return at
		at = at.get_parent()
	return scene as Node3D


func _merge(scene: Node, anchor: Node3D, material: Material, pieces: Array) -> void:
	var tool := SurfaceTool.new()
	var merged: Array[Node] = []
	var biggest := 0.0
	var piece_name := ""
	for piece: MeshInstance3D in pieces:
		var at := Transform3D()
		var up: Node = piece
		while up != anchor:
			at = (up as Node3D).transform * at
			up = up.get_parent()
		if at.basis.determinant() <= 0.0:
			continue  # mirrored: its triangles would face the wrong way
		tool.append_from(piece.mesh, 0, at)
		merged.append(piece)
		var size := (at * piece.mesh.get_aabb()).size.length()
		if size > biggest:
			biggest = size
			piece_name = piece.name
	if merged.size() < 2:
		return
	var one := MeshInstance3D.new()
	one.mesh = _mesh_of(tool.commit_to_arrays(), material)
	for piece in merged:
		piece.get_parent().remove_child(piece)
		piece.free()
	anchor.add_child(one)
	one.name = piece_name
	one.owner = scene


static func _mesh_of(arrays: Array, material: Material) -> ArrayMesh:
	var mesh := ImporterMesh.new()
	mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, _square_tangents(arrays), [], {}, material, material.resource_name if material else "",
		Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	mesh.generate_lods(LOD_MERGE, LOD_SPLIT, [])
	return mesh.get_mesh()


# --- Fans -----------------------------------------------------------------------
## Takes the blades and the hub of the rear fan (the one at -Z) out of `fans`
## into a mesh of their own. The frame round them is the biggest loose part there.
func _take_out_rotor(fans: MeshInstance3D, rotor_name: String) -> void:
	if fans == null:
		return
	var arrays := fans.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var part_of := _loose_parts(points, corners)
	var boxes := {}
	for i in corners.size():
		var part: int = part_of[corners[i]]
		boxes[part] = boxes.get(part, AABB(points[corners[i]], Vector3.ZERO)).expand(points[corners[i]])
	var rear := boxes.keys().filter(func(part) -> bool: return boxes[part].end.z < 0.0)
	if rear.size() < 3:
		push_error("%s: %s has no loose blades to take out" % [get_source_file(), fans.name])
		return
	rear.sort_custom(func(a, b) -> bool: return boxes[a].size.length() > boxes[b].size.length())
	var turning := rear.slice(1)
	var moves := PackedInt32Array()
	var stays := PackedInt32Array()
	for corner in corners:
		if turning.has(part_of[corner]):
			moves.append(corner)
		else:
			stays.append(corner)
	var material := fans.mesh.surface_get_material(0)
	var rotor := MeshInstance3D.new()
	rotor.name = rotor_name
	rotor.transform = fans.transform
	rotor.mesh = _mesh_of(_only(arrays, moves), material)
	rotor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # the case round it does
	fans.mesh = _mesh_of(_only(arrays, stays), material)
	fans.get_parent().add_child(rotor)
	rotor.owner = fans.owner


## Which loose part each vertex belongs to: vertices at the same place, or on
## the same triangle, are in one.
static func _loose_parts(points: PackedVector3Array, corners: PackedInt32Array) -> PackedInt32Array:
	var up := PackedInt32Array()
	var at := {}
	for i in points.size():
		var spot := points[i].snappedf(0.00005)
		up.append(at.get_or_add(spot, i))
	var top := func(i: int) -> int:
		while up[i] != i:
			up[i] = up[up[i]]
			i = up[i]
		return i
	for i in range(0, corners.size(), 3):
		up[top.call(corners[i + 1])] = top.call(corners[i])
		up[top.call(corners[i + 2])] = top.call(corners[i])
	for i in points.size():
		up[i] = top.call(i)
	return up


## A surface's arrays with only these triangles, and only the vertices they use.
static func _only(arrays: Array, corners: PackedInt32Array) -> Array:
	var count: int = arrays[Mesh.ARRAY_VERTEX].size()
	var place := {}
	var new_corners := PackedInt32Array()
	for corner in corners:
		new_corners.append(place.get_or_add(corner, place.size()))
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for kind in Mesh.ARRAY_INDEX:
		if arrays[kind] == null:
			continue
		var each: int = arrays[kind].size() / count
		var kept = arrays[kind].duplicate()
		kept.resize(place.size() * each)
		for corner in place:
			for k in each:
				kept[place[corner] * each + k] = arrays[kind][corner * each + k]
		out[kind] = kept
	out[Mesh.ARRAY_INDEX] = new_corners
	return out


## The middle a fan turns round: the balance point of its surface. (The middle
## of its box is up to 2 mm off: seven blades don't reach equally far each way.)
static func _hub(mesh: Mesh) -> Vector3:
	var sum := Vector3.ZERO
	var area := 0.0
	var faces := mesh.get_faces()
	for i in range(0, faces.size(), 3):
		var size := (faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i]).length()
		sum += (faces[i] + faces[i + 1] + faces[i + 2]) / 3.0 * size
		area += size
	return sum / area if area > 0.0 else mesh.get_aabb().get_center()


## Turns every tangent square to its normal. A few of the models' aren't, and
## the compressed mesh stores the two as one rotation, so those corners would
## come out black.
static func _square_tangents(arrays: Array) -> Array:
	if arrays[Mesh.ARRAY_TANGENT] == null or arrays[Mesh.ARRAY_NORMAL] == null:
		return arrays
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
	for i in normals.size():
		var normal := normals[i].normalized()
		var tangent := Vector3(tangents[i * 4], tangents[i * 4 + 1], tangents[i * 4 + 2])
		tangent -= normal * normal.dot(tangent)
		if tangent.length() < 0.01:
			tangent = normal.cross(Vector3.UP if absf(normal.y) < 0.9 else Vector3.RIGHT)
		tangent = tangent.normalized()
		normals[i] = normal
		tangents[i * 4] = tangent.x
		tangents[i * 4 + 1] = tangent.y
		tangents[i * 4 + 2] = tangent.z
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	return arrays
