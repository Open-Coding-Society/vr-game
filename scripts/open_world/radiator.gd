extends RefCounted
## A part whose radiator hangs on hoses (the 360 mm liquid cooler, the GTX
## 1070 with its own water cooler). On the bench the radiator stays where the
## model has it. In a case it goes where a builder screws it, under the roof or
## behind the front fans, and the hoses are drawn again from the part to there:
## left as it was, it stuck out through the case's glass side.
##
## The numbers are the item's `radiator` in data/parts_catalog.json, in meters:
## pieces (what moves), hoses (the model's own, hidden in a case), anchor (the
## point of the pieces that goes to `spot`), spot and turn (where in the case,
## in its item's space, and degrees about its up), from and to (the two hoses'
## ends on the part and on the radiator), out_from and out_to (which way they
## leave) and hose (how thick, from the middle).

const WorldItem := preload("res://scripts/open_world/world_item.gd")
const HOSES := "CaseHoses"
const SIDES := 8
const STEPS := 14


## Puts `part`'s radiator in `case`, or back as the model has it for null.
static func mount(part: Node3D, data: Dictionary, case: Node3D) -> void:
	var look := part.get_node("Mesh")
	var old := look.get_node_or_null(HOSES)
	if old:
		look.remove_child(old)
		old.free()
	for piece_name in data.hoses:
		var piece := look.find_child(piece_name, true, false) as Node3D
		if piece:
			piece.visible = case == null
	var to_case := Transform3D()
	if case:
		to_case = part.global_transform.affine_inverse() * case.global_transform \
			* Transform3D(Basis(Vector3.UP, deg_to_rad(data.turn)), _point(data.spot)) * Transform3D(Basis(), -_point(data.anchor))
	for piece_name in data.pieces:
		var piece := look.find_child(piece_name, true, false) as Node3D
		if piece == null:
			continue
		if not piece.has_meta("bench"):
			piece.set_meta("bench", piece.transform)
		piece.transform = piece.get_meta("bench")
		if case:
			var above := WorldItem.relative(piece.get_parent(), part)
			piece.transform = above.affine_inverse() * to_case * above * piece.transform
	if case:
		look.add_child(_hoses(data, to_case))


static func _point(numbers: Array) -> Vector3:
	return Vector3(numbers[0], numbers[1], numbers[2])


## Both hoses as one mesh, in the part's space.
static func _hoses(data: Dictionary, to_case: Transform3D) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in data.from.size():
		var a := _point(data.from[i])
		var b := to_case * _point(data.to[i])
		var bend := a.distance_to(b) * 0.45
		_hose(st, a, a + _point(data.out_from) * bend, b + to_case.basis * _point(data.out_to) * bend, b, data.hose)
	var hoses := MeshInstance3D.new()
	hoses.name = HOSES
	hoses.mesh = st.commit()
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color("#1C1E22")
	rubber.roughness = 0.85
	hoses.material_override = rubber
	return hoses


## One hose along the curve a, b, c, d.
static func _hose(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, thick: float) -> void:
	var rings := []
	var side := (b - a).cross(Vector3.UP if absf((b - a).normalized().y) < 0.9 else Vector3.RIGHT).normalized()
	for i in STEPS + 1:
		var t := float(i) / STEPS
		var along := a.bezier_derivative(b, c, d, t).normalized()
		side = (side - along * side.dot(along)).normalized()
		var up := along.cross(side)
		var ring := []
		for k in SIDES:
			var angle := TAU * k / SIDES
			ring.append([a.bezier_interpolate(b, c, d, t), side * cos(angle) + up * sin(angle)])
		rings.append(ring)
	for i in STEPS:
		for k in SIDES:
			var next := (k + 1) % SIDES
			for corner in [[i, k], [i + 1, k], [i + 1, next], [i, k], [i + 1, next], [i, next]]:
				var p: Array = rings[corner[0]][corner[1]]
				st.set_normal(p[1])
				st.add_vertex(p[0] + p[1] * thick)
