extends RefCounted
## Room on Open World's desk: how big each thing really is, and where there's
## a free place for it. Pure geometry over the parts' own looks, so a new item
## lands beside the others whatever its size, and a part let go on top of a
## bigger one ends up next to it, not lost inside it.

const GrabbablePart := preload("res://scripts/grabbable_part.gd")

## The part of the worktop things are put on (x and z, meters): in front of
## the panels, and inside what the laptop's camera sees.
const AREA := Rect2(-0.57, -0.31, 1.14, 0.63)
## A tall thing may stand this much further over the mat's right edge (meters),
## still on the desk: a case anywhere else hides the tiles to spawn from.
const TALL_FURTHER := 0.17
## How finely it's searched, and how far apart things are left (meters).
const STEP := 0.02
const GAP := 0.008
## Things this far into each other (meters) still count as side by side.
const TOUCH := 0.003
## A thing this tall (meters) can hide the panels, so it's put where it hides
## the least; and one this high can hide what's behind it on the desk.
const TALL := 0.15
const SEEN_OVER := 0.08
## How much further (meters) a new thing may go to be seen, to not hide another
## thing on the desk, to not hide a point on a panel or the monitor, and to not
## hide one of the category tabs: without those there's no way to the rest.
const HIDDEN_COST := 2.0
const HIDES_THING_COST := 1.0
const HIDES_COST := 0.15
const HIDES_TAB_COST := 0.6


## The boxes around a part's look, in its own space: one, or two for a part
## with a radiator on hoses (`radiator`, its pieces' names). The hoses
## (`skip`), link lights and name tags don't count. The part must be in the
## scene.
static func measure(part: Node3D, radiator: Array = [], skip: Array = []) -> Array[AABB]:
	var look := part.get_node_or_null("Plug")
	if look == null:
		look = part.get_node_or_null("Mesh")
	var out: Array[AABB] = [AABB(), AABB()]
	var found := [false, false]
	var to_part := part.global_transform.affine_inverse()
	for piece in ([look] + look.find_children("*", "VisualInstance3D", true, false) if look else []):
		if not piece is VisualInstance3D or piece is Label3D or piece.name == "Light" or not piece.is_visible_in_tree():
			continue
		if String(piece.name) in skip:
			continue
		var on := 1 if String(piece.name) in radiator else 0
		var box: AABB = (to_part * piece.global_transform) * piece.get_aabb()
		out[on] = out[on].merge(box) if found[on] else box
		found[on] = true
	if not found[0]:
		out[0] = AABB(Vector3(-0.05, 0, -0.05), Vector3(0.1, 0.05, 0.1))
	if not found[1]:
		out.remove_at(1)
	return out


## A part's boxes, as measured when it was made (open_world.gd keeps them).
static func own_boxes(part: Node) -> Array:
	return part.get_meta("boxes", [])


## The room a part takes up in the world, with everything snapped into it.
static func boxes(part: Node3D) -> Array[AABB]:
	var out: Array[AABB] = []
	for b in own_boxes(part):
		out.append(part.global_transform * b)
	for zone in part.get_meta("ports", []):
		for inside in zone.installed_parts:
			out.append_array(boxes(inside))
	return out


## The same, from the part's origin: what has to fit where the part goes.
static func shape(part: Node3D) -> Array[AABB]:
	var out: Array[AABB] = []
	for b in boxes(part):
		out.append(AABB(b.position - part.global_position, b.size))
	return out


## How far a part's origin is above its lowest point: how high it stands.
static func stand(part: Node) -> float:
	var low := 0.0
	for b in own_boxes(part):
		low = minf(low, b.position.y)
	return -low


## True when a thing of this shape fits at `at` without being inside anything.
static func fits(thing: Array, at: Vector3, taken: Array) -> bool:
	for b in thing:
		var there := AABB(b.position + at, b.size)
		for t in taken:
			var from: Vector3 = there.position.max(t.position)
			var to: Vector3 = there.end.min(t.end)
			if to.x - from.x > TOUCH and to.z - from.z > TOUCH and to.y > from.y + 0.0005:
				return false
	return true


## The best free place for a thing of this shape (its origin), as near `want`
## as it can be, or null when there's no room left on the desk. `eye` is where
## the player looks from: a place they can't see is a last choice, and so is
## one that hides another thing (the middles of `things`) or, for something
## tall, any of `keep_seen` ([point, cost], on the panels). `along` favours places to
## the side over ones in front or behind.
static func find(thing: Array, want: Vector3, taken: Array, eye: Vector3, keep_seen: Array = [], things: Array = [], along := 1.0) -> Variant:
	var least := Vector2(-INF, -INF)
	var most := Vector2(INF, INF)
	var top := 0.0
	var blocked: Array[Rect2] = []
	for b in thing:
		least = least.max(AREA.position - Vector2(b.position.x, b.position.z))
		most = most.min(AREA.end - Vector2(b.end.x, b.end.z))
		top = maxf(top, b.end.y)
		for t in taken:
			if b.position.y + want.y < t.end.y - 0.0005 and b.end.y + want.y > t.position.y + 0.0005:
				blocked.append(Rect2(t.position.x - b.end.x, t.position.z - b.end.z, t.size.x + b.size.x, t.size.z + b.size.z).grow(GAP))
	var in_front := taken.filter(func(t) -> bool: return t.size.y > SEEN_OVER)
	if top > TALL:
		most.x += TALL_FURTHER
	var hides := []
	if top > SEEN_OVER:
		hides = things.map(func(point) -> Array: return [point, HIDES_THING_COST])
	if top > TALL:
		hides.append_array(keep_seen)
	var best = null
	var best_cost := INF
	var x := least.x
	while x <= most.x:
		var z := least.y
		while z <= most.y:
			var at := Vector3(x, want.y, z)
			var cost := Vector2(x - want.x, (z - want.z) * along).length()
			z += STEP
			if cost >= best_cost or blocked.any(func(r) -> bool: return r.has_point(Vector2(at.x, at.z))):
				continue
			var middle := at + Vector3(0, top * 0.5, 0)
			for t in in_front:
				if t.intersects_segment(eye, middle) != null:
					cost += HIDDEN_COST
					break
			for point in hides:
				if cost >= best_cost:
					break
				if thing.any(func(b) -> bool: return AABB(b.position + at, b.size).intersects_segment(eye, point[0]) != null):
					cost += point[1]
			if cost < best_cost:
				best_cost = cost
				best = at
		x += STEP
	return best
