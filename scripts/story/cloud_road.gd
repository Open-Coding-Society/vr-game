extends MeshInstance3D
## A road through the Cloud between two ports, for "The whole trip": the packets
## ride it like a cable (scripts/network/packet_flow.gd asks both the same
## things), but it's longer, goes by way of any points it's given, and is dark
## until something has travelled it.

const CloudStyle := preload("res://scripts/cloud/cloud_style.gd")

const PIECES := 24
const SIDES := 6
const RADIUS := 0.009

## The two ports it joins, and the points between them, in the scene's space.
@export var from: NodePath
@export var to: NodePath
@export var via := PackedVector3Array()
## How much faster than on a desk the packets ride it.
@export var pace := 2.2

var port_a: Area3D
var port_b: Area3D
var lit := false
var _curve := Curve3D.new()

static var _bright: StandardMaterial3D
static var _dark: StandardMaterial3D


func build() -> void:
	port_a = get_node(from)
	port_b = get_node(to)
	var points := [port_a.snap_transform().origin] + Array(via) + [port_b.snap_transform().origin]
	for i in points.size():
		var before: Vector3 = points[maxi(i - 1, 0)]
		var after: Vector3 = points[mini(i + 1, points.size() - 1)]
		var lean := (after - before) / 6.0
		_curve.add_point(points[i], -lean, lean)
	if _bright == null:
		_bright = _flat(CloudStyle.CYAN)
		_dark = _flat(CloudStyle.TOWER_DARK)
	global_transform = Transform3D.IDENTITY
	mesh = _tube()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	light_up(false)


func light_up(on: bool) -> void:
	lit = on
	material_override = _bright if on else _dark


func is_plugged() -> bool:
	return port_a != null


func wire_point(t: float) -> Vector3:
	return _curve.sample_baked(clampf(t, 0.0, 1.0) * _curve.get_baked_length())


## How long the ride is, not the road: out here the packets go faster.
func wire_length() -> float:
	return _curve.get_baked_length() / pace


func _tube() -> ArrayMesh:
	var points := PackedVector3Array()
	var corners := PackedInt32Array()
	for i in PIECES + 1:
		var at := wire_point(float(i) / PIECES)
		var ahead := (wire_point((i + 0.5) / PIECES) - wire_point((i - 0.5) / PIECES)).normalized()
		var side := ahead.cross(Vector3.UP).normalized()
		var up := side.cross(ahead)
		for s in SIDES:
			var turn := TAU * s / SIDES
			points.append(at + (side * cos(turn) + up * sin(turn)) * RADIUS)
			if i < PIECES:
				var a := i * SIDES + s
				var b := i * SIDES + (s + 1) % SIDES
				corners.append_array([a, b, a + SIDES, b, b + SIDES, a + SIDES])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = corners
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


static func _flat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = color
	return mat
