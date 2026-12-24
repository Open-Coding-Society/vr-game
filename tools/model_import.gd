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
	"*_fan", "*_fan_1", "*_fan_2", "*_fan_rotor", "*_radiator", "*_tubes", "*_tube_fittings", "*_fans", "*_fan_rotors",  # can turn or move
	"*_led", "*_leds", "*_lightbar",  # can light up
]
## These have a "_fans" piece that is several fixed fans in one: nothing turns it.
const KEEP_NOT := ["case_fans", "pc_tower_fans", "rig_frame_fans"]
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
	_merge_pieces(scene)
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
	var mesh := ImporterMesh.new()
	mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, _square_tangents(tool.commit_to_arrays()), [], {}, material, material.resource_name if material else "",
		Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	mesh.generate_lods(LOD_MERGE, LOD_SPLIT, [])
	var one := MeshInstance3D.new()
	one.mesh = mesh.get_mesh()
	for piece in merged:
		piece.get_parent().remove_child(piece)
		piece.free()
	anchor.add_child(one)
	one.name = piece_name
	one.owner = scene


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
