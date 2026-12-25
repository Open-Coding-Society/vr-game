extends Node3D
## What makes the lab look used: posters, a whiteboard, two lab PCs, boxes, and
## the places that fill up as the player gets on:
## - the parts shelf gets one thing for each finished act
## - the tool board gets a tool once the player has done a task with it
## - the rack gets its three servers after Build a mini server rack
## - the wall clock (scripts/room/wall_clock.gd)
##
## room.gd adds this as the room's "LabExtras", one of its VIRTUAL_ROOM, so it
## moves with the floor (Desk height) and hides on a real desk. With Room extras
## on "hide" it isn't made at all. Nothing here can be touched or grabbed,
## nothing moves, and nothing casts a real shadow. What's new is simply there the
## next time a mission opens.
##
## Light for the Quest: all of it is models/room/lab_extras.scn, a few meshes
## with two shared pictures and one of painted shadows, made by tools/make_lab_extras.gd from models/ocs
## and simple shapes. What hasn't been earned folds away in the shader.

const Progress := preload("res://scripts/progress/progress.gd")
const WallClock := preload("res://scripts/room/wall_clock.gd")

const DATA := "res://data/lab.json"
const MESHES := "res://models/room/lab_extras.scn"
const SHADER := preload("res://scripts/room/lab_extras.gdshader")
const SHADOW_SHADER := preload("res://scripts/room/lab_shadow.gdshader")
const PICTURES := {
	"Pieces": ["res://models/room/lab_pieces.png", "res://models/room/lab_pieces_orm.png"],
	"Prints": ["res://models/room/lab_prints.png", ""],
}
const NODE_NAME := "LabExtras"
## The Room extras setting (Settings): "show" or "hide".
const SETTING := "room_extras"

## data/lab.json, and the materials, kept from the first mission on.
static var _data := {}
static var _materials := {}

## The ids of the things that are out now ("act_irl_1", "screwdriver", "rack").
var shown: Array = []
var clock: WallClock


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	return _data


## Changes with every word in lab.json. The meshes keep the one they were made
## from, so a test can tell when the pictures are older than the words.
static func fingerprint() -> String:
	return JSON.stringify(data()).md5_text()


## Whether the player wants the extras (they do unless they said Hide).
static func wanted(saves: Node) -> bool:
	return saves == null or str(saves.setting(SETTING, "show")) != "hide"


## Everything that comes and goes, in the order of the shader's bits. Bit 0 is
## what's always there.
static func things() -> Array:
	return data().shelf.map(func(t) -> String: return t.id) + data().tools.map(func(t) -> String: return t.id) + [data().rack.id]


## What this player has earned, and the lab's own tools.
static func earned(profile: Dictionary) -> Array:
	var out := []
	var acts: Array = Progress.acts(Progress._story_map(), profile)
	for thing in data().shelf:
		if acts.any(func(act) -> bool: return act.chapter == thing.chapter and act.number == int(thing.act) and act.done):
			out.append(thing.id)
	for thing in data().tools + [data().rack]:
		if not thing.has("tasks") or thing.tasks.any(func(id) -> bool: return is_done(profile, id)):
			out.append(thing.id)
	return out


## Whether a task was ever finished, in Story Mode or in Free Play.
static func is_done(profile: Dictionary, task_id: String) -> bool:
	return profile.get("free_play", {}).has(task_id) or profile.get("story", {}).values().any(
		func(chapter: Dictionary) -> bool: return chapter.get("completed", []).has(task_id))


static func bits(ids: Array) -> int:
	var all := things()
	var out := 1
	for id in ids:
		out |= 1 << (all.find(id) + 1)
	return out


func _ready() -> void:
	name = NODE_NAME
	if not ResourceLoader.exists(MESHES):
		return  # the lab as it was
	add_child(load(MESHES).instantiate())
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.material_override = _material("Shadows" if mesh.name == "Shadows" else "Pieces" if mesh.name.ends_with("Pieces") else "Prints")
	clock = WallClock.new()
	add_child(clock)
	var saves := get_node_or_null("/root/SaveService")
	show_only(earned(saves.profile) if saves else [])


func show_only(ids: Array) -> void:
	shown = ids
	for kind in PICTURES:
		_material(kind).set_shader_parameter("shown", bits(ids))


static func _material(kind: String) -> ShaderMaterial:
	if not _materials.has(kind):
		var material := ShaderMaterial.new()
		_materials[kind] = material
		if not PICTURES.has(kind):
			material.shader = SHADOW_SHADER
			return material
		material.shader = SHADER
		material.set_shader_parameter("picture", load(PICTURES[kind][0]))
		if PICTURES[kind][1] != "":
			material.set_shader_parameter("surface", load(PICTURES[kind][1]))
			material.set_shader_parameter("metal", 1.0)
			material.set_shader_parameter("rough", 1.0)
	return _materials[kind]
