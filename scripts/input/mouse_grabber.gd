extends Node
## The laptop's grab/drop layer: press on a part to pick it up, move the mouse
## to carry it above the table, release to drop it.
##
## VR rule 5: this is the only script that knows about the mouse. Parts and
## SnapZones only see grab() and drop(), so a controller or hand grabber can
## replace this node later without touching the game.
##
## What the player points at is what counts:
## - A held part rides in front of whatever is under the cursor, so it never
##   disappears behind a tower or under a panel.
## - Let go, it's judged by what the middle of the part covers on the screen:
##   the slot seen there (see aim_at), or the surface there.
## - It doesn't jump when it's picked up. The part keeps the place it had under
##   the cursor, and its middle eases to the cursor as it's carried away. A
##   click that goes nowhere puts it back, whatever it's lying on.

const GrabbablePart := preload("res://scripts/grabbable_part.gd")
const SnapZone := preload("res://scripts/snap_zone.gd")

## Emitted when a part is picked up or let go, for hints and sounds.
signal part_grabbed(part)
signal part_dropped(part)

## The window height the pixel distances below are for; they grow with it.
const PIXELS_FOR := 720.0
## Let go closer than this to where it was pressed (pixels), it was a click.
const CLICK_PX := 6.0
## A part is centered on the cursor once it has been carried this far (pixels).
const EASE_PX := 48.0
## A held part stays this far in front of what's under the cursor (meters).
const IN_FRONT := 0.025
## And no further from the eye than this, so it doesn't go through the wall.
const FURTHEST := 1.5
## How far behind the front of something solid a plug or a slot can still be
## reached (meters): a port sits in its tower's box, not in front of it.
const INTO_BODY := 0.2
## The cursor is on a slot when it's this close to where the part would go
## (meters), even if it points past the slot's box at that height.
const ON_PLACE := 0.015
## A slot whose box the ray only passes through counts when the ray comes this
## close to the slot itself (meters).
const BY_PLACE := 0.035
## This near a slot's place (meters), nothing beside it has a say.
const RIGHT_ON := 0.004
## Two ports this close together share a word ("USB").
const SHARED_WORD := 0.05
## How far from a wire a press still takes hold of it (pixels).
const WIRE_PX := 5.0
const WIRE_STEPS := 12
## A device's box is a little bigger than the device: a wire this far behind its
## front (meters) can still be seen.
const BEHIND_EDGE := 0.07

## The camera the mouse looks through.
@export var camera: Camera3D
## Height (meters) a held part is carried at: a little above the table top so
## it clears the other parts.
@export var carry_height: float = 0.95
## How far the mouse ray reaches (meters).
@export var reach: float = 5.0

var held: GrabbablePart = null

## The cursor now, where it was pressed, and the furthest it has been from there.
var _cursor := Vector2.ZERO
var _pressed_at := Vector2.ZERO
var _travel := 0.0
## Where on the part it was pressed: how far along the ray that was, and the
## part's middle seen from there.
var _press_depth := 0.0
var _press_offset := Vector3.ZERO
## What a held part must stay in front of: [[to its own space, its box], ...].
var _in_the_way: Array = []


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			try_grab_at(event.position)
		elif held:
			carry_to(event.position)
			release()
	elif event is InputEventMouseMotion and held:
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			carry_to(event.position)
		else:
			# The button came up where the game couldn't hear it.
			cancel()


func _notification(what: int) -> void:
	# Alt+Tab in the middle of a drag: the release goes to another window.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		cancel()


## Picks up the part under a screen position, if there is one. Returns it, or null.
func try_grab_at(screen_pos: Vector2) -> GrabbablePart:
	if held or camera == null:
		return null
	var hit := _part_hit(screen_pos)
	if hit.is_empty():
		hit = _wire_hit(screen_pos)
	var part: GrabbablePart = hit.get("part")
	if part:
		part.waits_for_pull = true
	if part and part.grab():
		held = part
		_cursor = screen_pos
		_pressed_at = screen_pos
		_travel = 0.0
		_press_depth = camera.project_ray_origin(screen_pos).distance_to(hit.position)
		_press_offset = part.middle() - hit.position
		_in_the_way = _boxes_around(part)
		part_grabbed.emit(part)
		return part
	return null


## Carries the held part to a screen position.
func carry_to(screen_pos: Vector2) -> void:
	if held == null or camera == null:
		return
	_cursor = screen_pos
	_travel = maxf(_travel, screen_pos.distance_to(_pressed_at) / _pixel_scale())
	if held.is_installed:
		if _travel < CLICK_PX:
			return  # Still a click: the plug stays in its port.
		held.pull()
	var origin := camera.project_ray_origin(screen_pos)
	var direction := camera.project_ray_normal(screen_pos)
	var picked_up := origin + direction * _press_depth + _press_offset
	var riding := origin + direction * _carry_depth(origin, direction)
	held.move_middle(picked_up.lerp(riding, smoothstep(0.0, EASE_PX, _travel)))


## Lets go of the held part without dropping it anywhere: it goes straight
## back where it was. Missions use it for a part that can't be touched yet.
func cancel() -> void:
	if held == null:
		return
	var part := _let_go()
	part.cancel_grab()
	if part.free_placement and not part.is_installed:
		part_dropped.emit(part)  # Open World sets it down, or back in its port.


func release() -> void:
	if held == null:
		return
	if _cursor.distance_to(_pressed_at) < CLICK_PX * _pixel_scale():
		cancel()
		return
	var aim := aim_at(camera.unproject_position(held.middle()), held)
	var part := _let_go()
	part.drop(aim.point, aim.zones)
	part_dropped.emit(part)


## The grabbable part under a screen position, or null.
func part_at(screen_pos: Vector2) -> GrabbablePart:
	return _part_hit(screen_pos).get("part")


## Where a screen position points, for dropping `part` there: {point, zones}.
## `zones` are the slots under the cursor and `point` is where on the nearest
## one; with none, `point` is on the surface under the cursor.
##
## A slot's box can reach well above the place the player sees, so the ray
## often passes through the boxes of slots in front of the one it points at.
## Those only count when it points at no slot's own place, and only if they take
## the part: passing over the wrong slot is no mistake.
##
## A slot's own word (its label) is the slot too, unless the cursor is right on
## another one.
func aim_at(screen_pos: Vector2, part: GrabbablePart) -> Dictionary:
	var origin := camera.project_ray_origin(screen_pos)
	var direction := camera.project_ray_normal(screen_pos)
	var solid := _first_body(origin, direction, part)
	var on := []
	var through := []
	var named: SnapZone = null
	for zone: SnapZone in get_tree().get_nodes_in_group(SnapZone.GROUP):
		if not zone.is_listening() or part.is_ancestor_of(zone):
			continue
		if named == null and zone.is_named_at(origin, direction):
			named = zone
		var span := zone.ray_span(origin, direction)
		if span == Vector2.ZERO:
			continue
		var best := {}
		for place: Vector3 in zone.places_for(part):
			var nearest := (place - origin).dot(direction)
			var miss := place.distance_to(origin + direction * nearest)
			# The ray at the height of the place, if that's in the slot's box. On a
			# case that leans back, "height" leans with it.
			var up := zone.lean()
			var depth := up.dot(place - origin) / up.dot(direction) if absf(up.dot(direction)) > 0.01 else nearest
			var is_on := depth >= span.x and depth <= span.y
			if not is_on:
				depth = clampf(nearest, span.x, span.y)
			if best.is_empty() or miss < best.miss:
				best = {"zone": zone, "miss": miss, "depth": depth, "on": is_on or miss <= ON_PLACE}
		if solid == 0.0 or best.depth <= solid + INTO_BODY:
			(on if best.on else through).append(best)
	var nearest_place := INF
	for aim in on:
		nearest_place = minf(nearest_place, aim.miss)
	for place in part.other_places():
		var to_place: Transform3D = place[0].affine_inverse()
		var at = place[1].intersects_ray(to_place * origin, to_place.basis * direction)
		if at != null and nearest_place > RIGHT_ON:
			return {"point": place[0] * at, "zones": []}
	var aimed: Array = on if not on.is_empty() else through.filter(func(a) -> bool: return a.miss <= BY_PLACE and a.zone.can_take(part))
	if named and not on.any(func(a) -> bool: return a.miss <= ON_PLACE):
		named = _sharing_the_word(named, part)
		return {"point": named.places_for(part)[0], "zones": [named]}
	if aimed.is_empty():
		var floor_depth := solid if solid > 0.0 else _plane_depth(origin, direction)
		return {"point": origin + direction * minf(floor_depth, FURTHEST), "zones": []}
	aimed.sort_custom(func(a, b) -> bool: return a.miss < b.miss)
	return {"point": origin + direction * aimed[0].depth, "zones": aimed.map(func(a): return a.zone)}


## The slot a word stands for, for this part: `zone`, whose word it is, or when
## that one is taken, a free one just like it right beside it.
func _sharing_the_word(zone: SnapZone, part: GrabbablePart) -> SnapZone:
	if zone.can_take(part) or zone.accepts != part.part_type:
		return zone
	var at := zone.snap_transform().origin
	for other: SnapZone in get_tree().get_nodes_in_group(SnapZone.GROUP):
		if other.accepts == zone.accepts and other.can_take(part) and other.is_listening() \
				and other.snap_transform().origin.distance_to(at) <= SHARED_WORD:
			return other
	return zone


func _let_go() -> GrabbablePart:
	var part := held
	held = null
	_in_the_way = []
	return part


func _pixel_scale() -> float:
	return maxf(camera.get_viewport().get_visible_rect().size.y / PIXELS_FOR, 0.1)


## The part under a screen position and where the ray meets it: {part,
## position}, or {} for none. The ray goes on past a body that can't be picked
## up, because a tower's or a switch's box covers the plugs in its ports.
func _part_hit(screen_pos: Vector2) -> Dictionary:
	var origin := camera.project_ray_origin(screen_pos)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + camera.project_ray_normal(screen_pos) * reach)
	var skip: Array[RID] = []
	var first := -1.0
	for i in 16:
		query.exclude = skip
		var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			return {}
		var depth := origin.distance_to(hit.position)
		if first >= 0.0 and depth > first + INTO_BODY:
			return {}
		if hit.collider is GrabbablePart and hit.collider.can_grab():
			return {"part": hit.collider, "position": hit.position}
		# A button or a panel is there to be pressed, not reached through.
		if hit.collider.has_meta("menu_screen") or hit.collider.get_parent().has_signal("pressed"):
			return {"blocked": true}
		if first < 0.0:
			first = depth
		skip.append(hit.rid)
	return {}


## A press on a cable's wire takes the plug at the nearer end of it, or the other
## one when that can't come out: {part, position}, or {}.
func _wire_hit(screen_pos: Vector2) -> Dictionary:
	var origin := camera.project_ray_origin(screen_pos)
	var direction := camera.project_ray_normal(screen_pos)
	var best := {}
	var best_depth := INF
	for cable in get_tree().get_nodes_in_group(&"cables"):
		if not cable.is_visible_in_tree() or cable.wire_ends().is_empty():
			continue
		for i in WIRE_STEPS + 1:
			var t := float(i) / WIRE_STEPS
			var at: Vector3 = cable.wire_point(t)
			# Between two of these points the wire is as good as straight.
			var next: Vector3 = cable.wire_point(minf(t + 1.0 / WIRE_STEPS, 1.0))
			var pair := Geometry3D.get_closest_points_between_segments(origin, origin + direction * reach, at, next)
			var depth := origin.distance_to(pair[0])
			if depth >= best_depth or camera.is_position_behind(pair[1]) \
					or camera.unproject_position(pair[1]).distance_to(screen_pos) > WIRE_PX * _pixel_scale():
				continue
			var ends := [cable.get_node_or_null("EndA"), cable.get_node_or_null("EndB")]
			if t >= 0.5:
				ends.reverse()
			for end in ends:
				if end is GrabbablePart and end.can_grab():
					best = {"part": end, "position": pair[1]}
					best_depth = depth
					break
	if best.is_empty():
		return best
	# Not a wire on the far side of something.
	var solid := _first_body(origin, direction, best.part)
	return best if solid == 0.0 or best_depth <= solid + BEHIND_EDGE else {}


## How far away the first body under the cursor is, the held part and what's
## in it aside. 0 for none.
func _first_body(origin: Vector3, direction: Vector3, part: GrabbablePart) -> float:
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * reach)
	var skip: Array[RID] = [part.get_rid()]
	for body in part.find_children("*", "CollisionObject3D", true, false):
		skip.append(body.get_rid())
	query.exclude = skip
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
	return origin.distance_to(hit.position) if hit else 0.0


## How far along the ray a held part rides: at carry_height, or in front of
## the first thing under the cursor when that's nearer.
func _carry_depth(origin: Vector3, direction: Vector3) -> float:
	var depth := minf(_plane_depth(origin, direction), FURTHEST)
	for thing in _in_the_way:
		var box: AABB = thing[1]
		var to_box: Transform3D = thing[0]
		var from := to_box * origin
		if box.has_point(from):
			continue  # The sky, the grid: we're inside it.
		var hit = box.intersects_ray(from, to_box.basis * direction)
		if hit != null:
			depth = minf(depth, origin.distance_to(to_box.affine_inverse() * hit) - IN_FRONT)
	return maxf(depth, 0.2)


func _plane_depth(origin: Vector3, direction: Vector3) -> float:
	var hit = Plane(Vector3.UP, carry_height).intersects_ray(origin, direction)
	return origin.distance_to(hit) if hit != null else INF


## The boxes of everything seen around `part`: the room itself aside, the wires,
## which move with it, and what only draws other things for them (Room's
## DRAWS_FOR_OTHERS): a mesh of all the desk's wires has a box as big as the desk.
func _boxes_around(part: GrabbablePart) -> Array:
	var out := []
	var scene: Node = get_parent().get_parent() if get_parent() else null
	if scene == null:
		return out
	for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or not mesh.is_visible_in_tree() or get_parent().is_ancestor_of(mesh) or part.is_ancestor_of(mesh) \
				or mesh.get_parent().has_method("wire_ends") or mesh.has_meta(&"draws_for_others"):
			continue
		out.append([mesh.global_transform.affine_inverse(), mesh.get_aabb()])
	return out
