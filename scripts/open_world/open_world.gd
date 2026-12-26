extends Node3D
## Open World (design plan §4; v1 in Phase 5, a real sandbox in Phase 8): your
## own desk in the cube room, with every part, cable, network device and tool
## in data/parts_catalog.json to spawn, and everything connects.
##
## - Parts snap into each other with the missions' SnapZones and rules
##   (scripts/open_world/world_item.gd): CPUs, RAM, graphics cards and M.2
##   drives into boards, boards and power supplies into cases. A wrong part
##   is turned away with the reason, as in Build your own PC.
## - Cables (the missions' cable.gd) plug into the ports on the models'
##   snap_* empties: power from the power supply to the board and the
##   graphics card, SATA, Ethernet, and the power cord to the power strip.
## - Power on: a power supply whose cord goes into the power strip switches
##   its build on. A complete build boots on the desk monitor; one with a
##   part missing says which (scripts/open_world/world_power.gd).
## - Networks: devices joined by Ethernet light their ports, and Check
##   network pings between them (Phase 3's NetworkGraph).
## - The multimeter: dropped on a part, a plug or the power strip, it reads it
##   (scripts/open_world/meter.gd).
## - Lab notes: a few true things that show up once, when a build earns them
##   (scripts/open_world/lab_notes.gd).
## - Saving: the layout, through SaveService, as the design plan's
##   {item, transform} entries. Phase 8 adds optional fields (uid, in, ends)
##   for what's snapped into what and where each cable is plugged in, so a
##   v1 layout still loads. It saves itself: a moment after each change, and
##   when you leave, close the game or the headset goes to sleep.

const GrabbablePart := preload("res://scripts/grabbable_part.gd")
const PartsCatalog := preload("res://scripts/parts/parts_catalog.gd")
const MenuTheme := preload("res://scripts/ui/menu_theme.gd")
const MenuScreen3D := preload("res://scripts/ui/menu_screen_3d.gd")
const WorldItem := preload("res://scripts/open_world/world_item.gd")
const WorldPower := preload("res://scripts/open_world/world_power.gd")
const WorldMenus := preload("res://scripts/open_world/world_menus.gd")
const Compatibility := preload("res://scripts/parts/compatibility.gd")
const Radiator := preload("res://scripts/open_world/radiator.gd")
const DeskSpace := preload("res://scripts/open_world/desk_space.gd")
const DeskLabel := preload("res://scripts/open_world/desk_label.gd")
const Meter := preload("res://scripts/open_world/meter.gd")
const DeskDrawing := preload("res://scripts/open_world/desk_drawing.gd")
const LabNotes := preload("res://scripts/open_world/lab_notes.gd")
const NetworkGraph := preload("res://scripts/network/network_graph.gd")
const NetworkDevice := preload("res://scripts/network/network_device.gd")

## Where "Back to menu" goes when Open World wasn't opened from the menu.
const MENU_SCENE := "res://scenes/menus/menu.tscn"
## The desk's top, and how far from its middle a part can be put down
## (meters): parts stay on the desk.
const TABLE_TOP := 0.9
const DESK_HALF := Vector2(0.57, 0.32)
## Where a new item appears, or as near it as there's room (desk_space.gd):
## small parts in front of the player, big ones (a footprint over SPAWN_BIG
## square meters) to the right, tall ones at the back. That keeps the middle
## from filling up with bits, so a whole PC's parts fit.
const SPAWN_SMALL_AT := Vector3(-0.05, TABLE_TOP, 0.22)
const SPAWN_BIG_AT := Vector3(0.42, TABLE_TOP, 0.16)
const SPAWN_TALL_AT := Vector3(-0.25, TABLE_TOP, -0.19)
const SPAWN_BIG := 0.02
## The most items the desk takes. Our budget is 150 draw calls: with 40 mixed
## items there are about 100 in view (desk_drawing.gd). A bigger desk from an
## older version still loads whole.
const MAX_ITEMS := 40
## Let go this close to where it was picked up (meters), a part was only
## clicked: it's put back.
const CLICKED := 0.004
## How close to an item (meters) a plug let go counts as on it: with the mouse
## it's on what the pointer is on, a hand is less exact.
const ON_ITEM_MOUSE := 0.01
const ON_ITEM_HAND := 0.04
## A plug let go on something with no port for it can still go to a port this
## near (meters) on what that's in: the board's socket behind the memory.
const PORT_NEAR := 0.08
## Put down further than this from where it was let go (meters), the panel says why.
const MOVED_FAR := 0.08
## This near a network port (meters), it's that port the player means.
const ON_PORT := 0.012
## How long after a change the desk saves itself (seconds): long enough that a
## run of changes is one save, short enough that a crash loses very little.
const AUTOSAVE_SECONDS := 1.5
## Positions are saved to this (meters): finer than anyone can see, and it
## keeps a big desk small enough to sync.
const SAVE_STEP := 0.0001
## A motherboard is picked up by its flat part, this thick (meters). A box as
## tall as its heatsinks would cover the CPU and memory, and the pointer would
## only ever find the board.
const BOARD_GRAB := 0.004
## How many names of devices fit on a PC's own screen.
const SCREEN_NAMES := 5
## Why a CPU under its cooler can't be pulled out.
const COOLER_FIRST := "Take the cooler off first."
## How long Clear the desk waits for the second press (seconds).
const CLEAR_SECONDS := 6.0
## How long a note over a part stays up (seconds): this, or longer for one that
## takes longer to read.
const NOTE_SECONDS := 4.0
const WORDS_PER_SECOND := 3.0
## What turns a running PC's fans and lights its LEDs. Loaded only if they're
## there: without them a PC runs as it always did.
const FAN_SPIN := "res://scripts/parts/fan_spin.gd"
const PART_LIGHTS := "res://scripts/parts/part_lights.gd"
## The wrist menu on the off hand: its size (meters) and pose on the hand.
const WRIST_SIZE := Vector2(0.22, 0.15)
const WRIST_PIXELS := 2400
const WRIST_TILT := -55.0
const WRIST_SPOT := Vector3(0, 0.05, 0.02)

@onready var room: Node3D = $Room
@onready var screen = $SpawnScreen
@onready var tools_screen = $ToolsScreen
@onready var pointer = $MenuPointer
@onready var items_node: Node3D = $Items
@onready var monitor = $Monitor/MonitorScreen
@onready var manager: Node = get_node_or_null("/root/TrainingManager")
@onready var saves: Node = get_node_or_null("/root/SaveService")

var catalog
var menus
## The wrist menu's screen (headset only), or null.
var wrist_screen = null
## The network as Phase 3's graph: every device item, and the Ethernet cables
## joining their ports. Rebuilt after every change.
var graph := NetworkGraph.new()
## The devices in a router's WAN port that belong on its LAN side.
var _on_wan: Array = []
## The switches with a cable that has both its ends in them.
var loops: Array = []
## What it was built from, [devices, the ports each cable joins], to tell when
## a change is about the network at all.
var _network := []
## Power supplies whose cord is in the power strip: did each one's PC start?
var powered: Dictionary = {}
## And what each said, to tell when a PC that still won't start has a new
## reason: the CPU is in now, so it's the memory that's missing.
var _said: Dictionary = {}
## The last power-on, as WorldPower.check returns it ({} before any).
var last_power: Dictionary = {}
## The item the pointer is on (null when none), and the label over it.
var hovered: Node3D = null
var hover_label: Label3D
var note_label: Label3D

## The lab notes (data/lab_notes.json), and the ones waiting for their turn to
## show: [note, the item it goes over]. The last one shown, until its time is up:
## if something else has to be said meanwhile, it comes back after.
var lab_notes: Array = LabNotes.load_all()
var _notes_due: Array = []
var _note_up: Array = []

## Draws the items in few draw calls.
var drawing: DeskDrawing

## How many times the desk has been worked out (tests: a loaded desk is once).
var refreshes := 0

## What was on the desk before any item: the tool rack and the monitor, as
## boxes nothing can be put in; and points on the panels and the monitor that
## a tall item shouldn't hide, with how much it matters.
var _fixtures: Array[AABB] = []
var _keep_seen: Array = []

## Models being got ready before they're asked for (_load_ahead): still to
## load, loading now, and loaded.
var _to_load: Array[String] = []
var _loading_look := ""
var _ready_looks: Array = []

## Every item, in the order they were put down.
var _items: Array[Node3D] = []
## A change is waiting to be worked out at the end of the frame.
var _refresh_waiting := false
var _count := 0
## What Undo takes back, oldest first: {spawned (an item's uid)} for a new
## item, or {entries (as in the saved layout), what} for things taken away.
var _undo: Array[Dictionary] = []
## The item the player last had in hand, or spawned: what Put away takes.
var _last_held: Node3D = null
## Seconds left to press Clear the desk again, once it has asked.
var _clear_asked := 0.0
var _leaving := false
var _note_left := 0.0
## The player changed something that isn't saved yet, and how long until it is.
var _unsaved := false
var _save_in := 0.0
## The player changed something since Open World opened: from then on this desk
## is the newest one, not the one a late sync brings.
var _touched := false
## The layout as the save has it, to tell when a sync brings another.
var _last_saved := []
## What came out of its slot as the desk loaded, and why ("" for nothing).
var _came_out := ""
## The layout is being put back: nothing is saved or worked out until it's done.
var _loading := false
## The player did something since the desk was last worked out: it may earn a
## lab note. A desk that was only loaded earns none.
var _by_player := false
## A loaded desk's PCs were left on: they don't start again, and make no sound.
var _quiet := false
## The board of a PC that has just failed its memory test: it beeps.
var _beeps: Node3D = null
var _fans = load(FAN_SPIN) if ResourceLoader.exists(FAN_SPIN) else null
var _leds = load(PART_LIGHTS) if ResourceLoader.exists(PART_LIGHTS) else null


func _ready() -> void:
	catalog = PartsCatalog.shared()
	pointer.camera = room.camera
	var side: String = saves.setting("pointer_hand", "right") if saves else "right"
	pointer.hand = room.get_node("XROrigin3D/LeftHand" if side == "left" else "XROrigin3D/RightHand")
	pointer.hand.pose = &"aim"
	pointer.use_vr(room.in_vr)
	room.grabber.part_dropped.connect(_on_part_dropped)
	room.grabber.part_dropped.connect(_on_profile_changed.unbind(1))
	room.grabber.part_grabbed.connect(_on_part_grabbed)
	room.back_button.pressed.connect(leave)
	room.back_button.position = $BackButtonSpot.position
	menus = WorldMenus.new(catalog, func(id: String) -> void: spawn(id))
	menus.category_shown.connect(_load_ahead)
	monitor.draw_only_changes()
	for panel in [screen, tools_screen]:
		panel.draws_at_rest = false
	menus.build_spawn(screen.ui_root)
	var actions := {"undo": undo, "away": put_away, "save": save_now, "power": power_on_all, "network": check_network, "back": leave}
	for id in actions:
		var action: Callable = actions[id]
		actions[id] = func() -> void:
			_stop_asking()
			action.call()
	actions["clear"] = ask_to_clear
	menus.build_tools(tools_screen.ui_root, actions)
	if room.in_vr:
		build_wrist_menu(room.get_node("XROrigin3D/RightHand" if side == "left" else "XROrigin3D/LeftHand"))
	hover_label = MenuTheme.room_label()
	hover_label.name = "HoverLabel"
	hover_label.visible = false
	add_child(hover_label)
	note_label = DeskLabel.note()
	note_label.name = "NoteLabel"
	note_label.visible = false
	add_child(note_label)
	drawing = DeskDrawing.new()
	drawing.name = "DeskDrawing"
	add_child(drawing)
	_note_fixtures()
	# The rack's tools have no slots here: over a CPU socket the screwdriver is
	# no mistake, it just goes back (_on_part_dropped).
	for tool in $ToolRack.find_children("*", "RigidBody3D", true, false):
		tool.free_placement = true
		tool.set_meta("rack_home", tool.home_transform)
	_count_notes()
	load_layout()
	monitor.visibility_changed.connect(_draw_desk)  # its little light
	if saves:
		saves.profile_changed.connect(_on_profile_changed)


## The wrist menu: a small panel on `hand` (the off hand) for quick spawning.
func build_wrist_menu(hand: Node3D) -> void:
	if wrist_screen:
		return
	wrist_screen = MenuScreen3D.new()
	wrist_screen.name = "WristMenu"
	wrist_screen.size = WRIST_SIZE
	wrist_screen.pixels_per_meter = WRIST_PIXELS
	wrist_screen.draws_at_rest = false
	wrist_screen.transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(WRIST_TILT), 0, 0)), WRIST_SPOT)
	hand.add_child(wrist_screen)
	menus.build_wrist(wrist_screen.ui_root)


# ---------------------------------------------------------------- items

## Every item id that can be spawned, category by category.
func item_ids() -> Array:
	var out := []
	for c in catalog.categories:
		out.append_array(catalog.in_category(c.id))
	return out


## The items in the world now, wherever they are (on the desk or snapped into
## another), in the order they were put down.
func items() -> Array:
	return _items.filter(func(n) -> bool: return is_instance_valid(n) and n.is_inside_tree() and not n.is_queued_for_deletion())


## The item named `uid`, or null.
func item(uid: String) -> Node3D:
	for n in items():
		if n.get_meta("uid") == uid:
			return n
	return null


## Puts a new item on the desk, in the free place nearest the spawn spot.
## Undo takes it away again. Returns null, and says why, when the
## desk has no room for it.
func spawn(item_id: String) -> Node3D:
	if items().size() >= MAX_ITEMS:
		_say("This desk takes %d items. Put something away first." % MAX_ITEMS)
		return null
	var made := place(item_id, Transform3D(Basis(), SPAWN_SMALL_AT))
	if made == null:
		return null
	var at = _free_place(made, _spawn_spot(made), 2.0)
	if at == null:
		remove_item(made)
		_say("There's no room for the %s. Push things together, or put something away." % catalog.item(item_id).name)
		return null
	_put(made, at)
	_undo.append({"spawned": made.get_meta("uid")})
	_last_held = made
	_say("")
	return made


## A category came up: its models are loaded in the background, one at a time,
## so the first of each doesn't freeze the picture as it's spawned. Only the
## category showing is kept ready, for the headset's memory.
func _load_ahead(category: String) -> void:
	_to_load.assign(catalog.in_category(category).map(func(id) -> String: return WorldItem.look_path(catalog.item(id))))
	_ready_looks.clear()


func _load_next() -> void:
	if _loading_look != "":
		if ResourceLoader.load_threaded_get_status(_loading_look) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		_ready_looks.append(ResourceLoader.load_threaded_get(_loading_look))
		_loading_look = ""
	if not _to_load.is_empty():
		var path: String = _to_load.pop_front()
		if ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path) == OK:
			_loading_look = path


## A model still loading as the scene closes is waited for, not left behind.
func _exit_tree() -> void:
	if _loading_look != "":
		ResourceLoader.load_threaded_get(_loading_look)
		_loading_look = ""


# ---------------------------------------------------------------- room on the desk

func _spawn_spot(made: Node3D) -> Vector3:
	if made.has_meta("ends"):
		return SPAWN_SMALL_AT
	var size: Vector3 = DeskSpace.own_boxes(made)[0].size
	if size.y > DeskSpace.TALL and size.x * size.z > SPAWN_BIG:
		return SPAWN_TALL_AT
	return SPAWN_BIG_AT if size.x * size.z > SPAWN_BIG else SPAWN_SMALL_AT


func _note_fixtures() -> void:
	for n in [$ToolRack, $Monitor]:
		var box := AABB()
		for piece in n.find_children("*", "VisualInstance3D", true, false):
			if not piece is Label3D and piece.is_visible_in_tree():
				var b: AABB = piece.global_transform * piece.get_aabb()
				box = box.merge(b) if box.has_volume() else b
		_fixtures.append(box)
	for x in [-0.45, -0.25, 0.0, 0.25, 0.45]:
		for y in [-0.4, 0.0, 0.4]:
			_keep_seen.append([tools_screen.global_transform * Vector3(tools_screen.size.x * x, tools_screen.size.y * y, 0), DeskSpace.HIDES_COST])
	# The three columns of tiles, each by its left, its middle and its right.
	for x in [-0.18, -0.1, -0.02, 0.03, 0.11, 0.19, 0.23, 0.31, 0.4]:
		for y in [-0.4, -0.15, 0.1]:
			_keep_seen.append([screen.global_transform * Vector3(screen.size.x * x, screen.size.y * y, 0), DeskSpace.HIDES_COST])
	# The category tabs, down the spawn panel's left side: hide those and
	# there's no way to spawn anything else.
	for y in [-0.42, -0.27, -0.12, 0.03, 0.18, 0.33]:
		_keep_seen.append([screen.global_transform * Vector3(screen.size.x * -0.38, screen.size.y * y, 0), DeskSpace.HIDES_TAB_COST])
	_keep_seen.append([_fixtures[1].get_center(), DeskSpace.HIDES_COST])


## The parts of an item that are put down on their own: the item itself, or a
## cable's two plugs.
func _loose_parts(item_node: Node3D) -> Array:
	var parts: Array = item_node.get_meta("ends") if item_node.has_meta("ends") else [item_node]
	return parts.filter(func(p) -> bool: return not p.is_installed)


## The room everything else on the desk takes up, as boxes.
func _taken(but: Array) -> Array[AABB]:
	var out: Array[AABB] = _fixtures.duplicate()
	for n in items():
		for part in _loose_parts(n):
			if not part in but:
				out.append_array(DeskSpace.boxes(part))
	return out


## A free place for `thing` (an item, or one plug) near `want`, or null.
func _free_place(thing: Node3D, want: Vector3, along := 1.0) -> Variant:
	var parts := _loose_parts(thing) if thing.has_meta("ends") else [thing]
	var shape: Array[AABB] = []
	for part in parts:
		var off := Vector3(part.global_position.x - thing.global_position.x, DeskSpace.stand(part), 0)
		for b in DeskSpace.shape(part):
			shape.append(AABB(b.position + off, b.size))
	var others := _taken(parts)
	var things: Array = others.slice(_fixtures.size()).map(func(b) -> Vector3: return b.get_center()) if others.size() < 40 else []
	return DeskSpace.find(shape, Vector3(want.x, TABLE_TOP, want.z), others, room.camera.global_position, _keep_seen, things, along)


## Stands an item on the desk at a point (a cable's plugs either side of it).
func _put(thing: Node3D, at: Vector3) -> void:
	if not thing.has_meta("ends"):
		thing.move_home(_on_desk(thing, at))
		return
	var ends: Array = thing.get_meta("ends")
	thing.global_position = Vector3(at.x, TABLE_TOP, at.z)
	for end in ends:
		if not end.is_installed:
			end.move_home(_on_desk(end, at + Vector3(end.global_position.x - thing.global_position.x, 0, 0)))


# ---------------------------------------------------------------- making and removing

## Makes an item and puts it at `at`. Returns it, or null for an unknown id.
func place(item_id: String, at: Transform3D, uid := "") -> Node3D:
	if uid == "":
		_count += 1
		uid = "i%d" % _count
	var made := WorldItem.make(catalog, item_id, uid)
	if made == null:
		return null
	made.transform = at
	items_node.add_child(made)
	_items.append(made)
	if made is GrabbablePart:
		_measure(made)
		_number_device(made)
		_add_display(made)
		if _leds:
			# A network device is always on: it answers pings.
			_leds.call("on" if made.part_type == &"device" else "off", made.get_node("Mesh"))
		made.removed.connect(_on_part_removed)
	else:
		for end in made.get_meta("ends"):
			end.set_meta("boxes", DeskSpace.measure(end))
			end.removed.connect(_on_part_removed)
	_touch()
	return made


## Measures a part, and gives it its grab boxes: around its look (its radiator
## apart, so the board between the two can be reached), or the ones its data
## gives.
func _measure(part: Node3D) -> void:
	var entry: Dictionary = catalog.item(part.get_meta("item"))
	var radiator: Dictionary = entry.get("radiator", {})
	part.set_meta("boxes", DeskSpace.measure(part, radiator.get("pieces", []), radiator.get("hoses", []) + [Radiator.HOSES]))
	for shape in part.find_children("CollisionShape3D*", "CollisionShape3D", false, false):
		part.remove_child(shape)
		shape.queue_free()
	_fit_shape(part, entry.get("grab_boxes", []))


## Radiators on hoses go to their place in the case they're now in, or back.
func _mount_radiators() -> void:
	for n in items():
		var data: Dictionary = catalog.item(n.get_meta("item")).get("radiator", {})
		if data.is_empty():
			continue
		var case := _outermost(n) as Node3D
		if case.part_type != &"case":
			case = null
		var id := case.get_instance_id() if case else 0
		if id != n.get_meta("in_case", 0):
			n.set_meta("in_case", id)
			Radiator.mount(n, data, case)
			drawing.forget(n)
			_measure(n)


## Takes an item away: what's snapped into it or plugged into it is let go
## and set down on the desk first, and so is it, from what it was in. What
## holds it in (the cooler on a CPU) comes off with it.
func remove_item(target: Node3D) -> void:
	if target == null or not is_instance_valid(target):
		return
	var plugs: Array = target.get_meta("ends") if target.has_meta("ends") else [target]
	for part in plugs:
		if part.is_installed:
			var was_in: Area3D = part.installed_zone
			was_in.remove(part)
			var host := WorldPower.owner_of(was_in)
			for zone in host.find_children("*", "Area3D", true, false) if host else []:
				if zone.get("prerequisites") != null and was_in in zone.prerequisites:
					for on_top in zone.installed_parts.duplicate():
						zone.remove(on_top)
						_set_down(on_top)
	for zone in target.find_children("*", "Area3D", true, false):
		if zone.get("installed_parts") == null or WorldPower.owner_of(zone) != target:
			continue
		for part in zone.installed_parts.duplicate():
			zone.remove(part)
			_set_down(part)
	_items.erase(target)
	target.queue_free()
	_touch()


## Undo: takes the newest spawned item that's still here away again, or puts
## back what Put away or Clear the desk took, whichever came last.
func undo() -> void:
	while not _undo.is_empty():
		var last: Dictionary = _undo.pop_back()
		if last.has("entries"):
			_restore(last.entries, last.get("plugs", []))
			_say("Put back %s." % last.what)
			return
		var newest := item(last.spawned)
		if newest:
			_say("Took away %s." % _the(newest))
			remove_item(newest)
			return
	_say("Nothing to undo.")


## Put away: takes the item the player last held off the desk, with what's
## snapped into it (a PC in its case goes in one go). Cables plugged into it
## stay. Undo brings it back.
func put_away() -> void:
	if not is_instance_valid(_last_held) or not _last_held in items():
		_say("Pick up the thing you want gone, put it down, then press Put away.")
		return
	var going := [_last_held]
	for n in items():
		var at: Node = n
		while at is GrabbablePart and at.is_installed and at != _last_held:
			at = WorldPower.owner_of(at.installed_zone)
		if at == _last_held and n != _last_held:
			going.append(n)
	var uids := going.map(func(n) -> String: return n.get_meta("uid"))
	var its_name := _the(_last_held)
	var before := layout()
	# The cables that stay, and where in it they were plugged.
	var plugs := []
	for e in before:
		for i in e.get("ends", []).size():
			if not e.uid in uids and e.ends[i].has("in") and e.ends[i]["in"].uid in uids:
				plugs.append([e.uid, i, e.ends[i]["in"]])
	_undo.append({"entries": before.filter(func(e) -> bool: return e.uid in uids), "what": its_name, "plugs": plugs})
	# Inside first, so nothing is let go onto the desk on the way.
	going.reverse()
	for n in going:
		remove_item(n)
	_say("Put away %s. Undo brings it back." % its_name)


## Clear the desk: asks first, on the button and the panel. A second press
## within a few seconds clears it; doing anything else calls it off.
func ask_to_clear() -> void:
	var count := items().size()
	if count == 0:
		_say("The desk is already empty.")
	elif _clear_asked > 0.0:
		_stop_asking()
		clear_desk()
		_say("Cleared the desk. Undo puts it all back.")
	else:
		_say("This takes %s off the desk. Press again to clear it." % ("all %d items" % count if count > 1 else "the one item"))
		_clear_asked = CLEAR_SECONDS
		menus.ask_to_clear(true)
		tools_screen.wake()


func _stop_asking() -> void:
	if _clear_asked != 0.0:
		tools_screen.wake()
	_clear_asked = 0.0
	menus.ask_to_clear(false)


## Removes every item from the desk. Undo puts them back, once.
func clear_desk() -> void:
	var entries := layout()
	_undo.clear()
	if not entries.is_empty():
		_undo.append({"entries": entries, "what": "everything"})
	_empty_desk()
	_touch()


## Takes everything off the desk, what's inside other things included, and
## turns the monitor off.
func _empty_desk() -> void:
	_items.clear()
	for n in items_node.get_children():
		n.queue_free()
	powered.clear()
	_said.clear()
	last_power = {}
	_notes_due.clear()
	_hide_note()
	monitor.turn_off()


# ---------------------------------------------------------------- snapping

## A part was let go. Over a port that takes it, it snaps in (and moves with
## that item from then on); over one that doesn't, it's turned away with the
## reason. Either way, anything not snapped in is set down on the desk.
func _on_part_dropped(part) -> void:
	if part.has_meta("rack_home"):
		if part.part_type == &"multimeter" and not part.let_go_at.is_equal_approx(part.picked_from * part.middle_offset()):
			_test_with(part)
		part.home_transform = part.get_meta("rack_home")
		part.return_home()
		return
	if not items_node.is_ancestor_of(part):
		return
	var picked = part.get_meta("picked_from") if part.has_meta("picked_from") else null
	if picked != null and part.global_position.distance_to(picked.origin) < CLICKED:
		part.move_home(picked)
		return
	# The player has moved on from an older reading or reason.
	if _note_up.is_empty():
		_hide_note()
		_say("")
	if part.get_meta("item", "") == "tool_multimeter" and _test_with(part):
		if picked != null:
			part.move_home(picked)
		else:
			_set_down(part)
		return
	_touch()
	var aim := _aim_of(part)
	var zone = _port_for(part, aim)
	if zone:
		if try_install(part, zone):
			return
		_note(_why_not(part, zone), part.global_position)
		# Turned away: back where it was picked up from, as in the missions,
		# not left inside whatever it was dropped on.
		if picked != null:
			part.move_home(picked)
			return
	elif part.has_meta("cable") and aim.item:
		_say("The %s has no port for this plug. %s" % [_name_of(aim.item), _where_to(part)])
	_set_down(part)


# ---------------------------------------------------------------- which port

## What the player let `part` go on: {point (where), origin (where that puts
## the part's own origin, which goes in the slot), offset (from one to the
## other: a long part is held by its middle), from (the eye, for the mouse),
## item}.
func _aim_of(part) -> Dictionary:
	var aim := {"point": part.global_position, "origin": part.global_position, "offset": Vector3.ZERO, "from": null, "item": null}
	if "let_go_at" in part:
		aim.point = part.let_go_at
		aim.offset = part.middle_offset()
		aim.origin = aim.point - part.global_basis * aim.offset
	if not room.in_vr:
		aim.from = room.camera.global_position
	aim.item = _item_at(aim.point, part)
	return aim


## The item whose grab boxes a point is on (or this near), the smallest when
## it's on several: the memory stick, not the board under it. On a plug that's
## in a port, that's the port's item. Null over the bare desk.
func _item_at(point: Vector3, but: Node3D) -> Node3D:
	var best := _part_at(point, but)
	return WorldPower.owner_of(best.installed_zone) if best and best.has_meta("cable") else best


## The item or the plugged-in plug at a point.
func _part_at(point: Vector3, but: Node3D) -> Node3D:
	var best: Node3D = null
	var best_gap := ON_ITEM_HAND if room.in_vr else ON_ITEM_MOUSE
	var best_size := INF
	var parts := []
	for n in items():
		parts.append_array(n.get_meta("ends").filter(func(e) -> bool: return e.is_installed) if n.has_meta("ends") else [n])
	for p in parts:
		if p == but or but.is_ancestor_of(p):
			continue
		for shape in p.find_children("CollisionShape3D*", "CollisionShape3D", false, false):
			var half: Vector3 = (shape.shape as BoxShape3D).size * 0.5
			var at: Vector3 = shape.global_transform.affine_inverse() * point
			var gap := at.distance_to(at.clamp(-half, half))
			var size := half.x * half.y * half.z
			if gap < best_gap - 0.001 or (gap < best_gap + 0.001 and size < best_size):
				best = p
				best_gap = gap
				best_size = size
	return best


## The port that decides about a drop, or null when it was on none.
##
## A plug goes to the item it was let go on: the nearest port there that takes
## it, wherever on the item that is. Ports are small, and on a PC they're at
## the back, where a mouse can't point. Any other part has to be over its own
## slot. Only a part that could go in somewhere, let go right on a port it
## doesn't fit, is turned away by it: a tool or a switch put down beside a
## power supply is just put down.
func _port_for(part, aim: Dictionary) -> Area3D:
	if part.has_meta("cable") and aim.item:
		var there := _port_on(part, aim.item, aim)
		if there:
			return there
	var over := []
	for n in items():
		if n.has_meta("ports") and n != part and not part.is_ancestor_of(n):
			for zone in n.get_meta("ports"):
				if zone in part.zones_under or _points_at(zone, aim):
					over.append(zone)
	var taking := over.filter(func(z) -> bool: return z.can_take(part) and z.compat_problem(part) == "")
	if not taking.is_empty():
		return _nearest(taking, aim)
	# Let go anywhere on a case, a part that has its place in there goes to it:
	# from the side, its back wall is in front of the board's posts.
	if aim.item and aim.item != part and aim.item.part_type == &"case":
		taking = WorldPower.ports(aim.item).filter(func(z) -> bool: return z.can_take(part) and z.compat_problem(part) == "")
		if not taking.is_empty():
			return _nearest(taking, aim)
	var on := over.filter(func(z) -> bool: return _points_at(z, aim) or _is_in(z, aim))
	var its_kind := on.filter(func(z) -> bool: return z.accepts == part.part_type)
	if not its_kind.is_empty():
		return _nearest(its_kind, aim)
	if part.part_type in [&"motherboard", &"psu"] or _goes_into(part).is_empty():
		return null
	on = on.filter(func(z) -> bool: return _is_in(z, aim))
	return _nearest(on, aim) if not on.is_empty() else null


## The port for a plug let go on `on`: a free one there that takes it; else
## one on what `on` is in (the board under a graphics card, or anything in
## the case, for a plug let go on the case). A full one, or one that takes
## another plug, when that's all there is: it says so.
func _port_on(plug, on: Node3D, aim: Dictionary) -> Area3D:
	var at := on
	while at:
		var ports: Array = WorldPower.ports(at)
		if at.part_type == &"case":
			ports = []
			for zone in WorldPower.ports(at):
				for inside in zone.installed_parts:
					ports.append_array(_ports_within(inside))
		var fit := ports.filter(func(z) -> bool: return z.accepts == plug.part_type)
		if at.part_type == &"case" and at != on:
			fit = fit.filter(func(z) -> bool: return _off(z, aim) < PORT_NEAR)
		if at.part_type == &"device" and not fit.is_empty():
			fit = _right_side(fit, plug, aim)
		var free := fit.filter(func(z) -> bool: return z.can_take(plug))
		if not fit.is_empty():
			return _nearest(free if not free.is_empty() else fit, aim)
		at = WorldPower.owner_of(at.installed_zone) if at.is_installed else null
	var others := WorldPower.ports(on).filter(func(z) -> bool: return z.accepts in _plug_types() and _off(z, aim) < PORT_NEAR)
	return _nearest(others, aim) if not others.is_empty() else null


## A router's WAN port and its LAN ports aren't one as good as the other: of
## `ports`, the ones on the side that was aimed at. A plug let go somewhere else
## on the router goes in LAN, or in WAN when it comes from the internet jack.
## Other devices have one side.
func _right_side(ports: Array, plug, aim: Dictionary) -> Array:
	var nearest := _nearest(ports, aim)
	var side := _network_port_name(nearest)
	if _off(nearest, aim) > ON_PORT and ports.any(func(z) -> bool: return _network_port_name(z) == "WAN port"):
		side = "LAN port"
		for end in plug.get_meta("cable").get_meta("ends"):
			var from := device_of(WorldPower.owner_of(end.installed_zone)) if end.is_installed else null
			if from and from.kind == "internet":
				side = "WAN port"
	return ports.filter(func(z) -> bool: return _network_port_name(z) == side)


## An item's ports, and those of everything in it.
func _ports_within(host: Node) -> Array:
	var out := WorldPower.ports(host).duplicate()
	for zone in WorldPower.ports(host):
		for inside in zone.installed_parts:
			if inside.has_meta("ports"):
				out.append_array(_ports_within(inside))
	return out


## The types of plug the cables have.
func _plug_types() -> Array:
	var out := []
	for id in catalog.in_category("cables"):
		for type in catalog.item(id).cable.ends:
			if not StringName(type) in out:
				out.append(StringName(type))
	return out


func _nearest(zones: Array, aim: Dictionary) -> Area3D:
	var best: Area3D = null
	for zone in zones:
		if best == null or _off(zone, aim) < _off(best, aim):
			best = zone
	return best


## How far off a port a drop was (meters). With the mouse that's across the
## line of sight, since the pointer can't say how deep in it meant.
func _off(zone: Area3D, aim: Dictionary) -> float:
	var place: Vector3 = zone.snap_transform() * aim.offset
	var gap: float = place.distance_to(aim.point)
	if aim.from == null:
		return gap
	var along: Vector3 = (aim.point - aim.from).normalized()
	return (place - aim.from).cross(along).length() + gap * 0.1


## True when the mouse points through a port's box, in the thing it's let go
## on (or in front of the bare desk): the part itself rides on top of the board
## and may not touch it.
func _points_at(zone: Area3D, aim: Dictionary) -> bool:
	if aim.from == null:
		return false
	if aim.item and _outermost(WorldPower.owner_of(zone)) != _outermost(aim.item):
		return false
	var shape := zone.get_node("CollisionShape3D") as CollisionShape3D
	var half: Vector3 = (shape.shape as BoxShape3D).size * 0.5
	var to_box := shape.global_transform.affine_inverse()
	return [aim.point, aim.origin].any(func(at: Vector3) -> bool:
		var past: Vector3 = at + (at - aim.from).normalized() * PORT_NEAR
		return AABB(-half, half * 2.0).intersects_segment(to_box * aim.from, to_box * past) != null)


## True when a part was let go right in a port's box.
func _is_in(zone: Area3D, aim: Dictionary) -> bool:
	var shape := zone.get_node("CollisionShape3D") as CollisionShape3D
	var half: Vector3 = (shape.shape as BoxShape3D).size * 0.5
	var to_box := shape.global_transform.affine_inverse()
	return [aim.point, aim.origin].any(func(at: Vector3) -> bool: return AABB(-half, half * 2.0).has_point(to_box * at))


## What an item is in, right out to what stands on the desk.
func _outermost(part: Node) -> Node:
	while part and part.is_installed:
		part = WorldPower.owner_of(part.installed_zone)
	return part


## "It goes into: 24-pin socket." for a plug let go on the wrong thing.
func _where_to(part) -> String:
	return "It goes into: %s." % ", ".join(_goes_into(part))


## Where a part was picked up from (on the desk), to send it back there if a
## port turns it away.
func _on_part_grabbed(part) -> void:
	if items_node.is_ancestor_of(part):
		_last_held = part.get_meta("cable") if part.has_meta("cable") else part
	if part.has_meta("picked_from"):
		part.remove_meta("picked_from")
	if items_node.is_ancestor_of(part) and not part.is_installed and part.global_position.is_equal_approx(part.home_transform.origin):
		part.set_meta("picked_from", part.global_transform)


## Snaps `part` into `zone` if the zone takes it (its type, rules and room).
## Returns true when it went in.
func try_install(part, zone) -> bool:
	var point := zone.get_node_or_null("SnapPoint") as Node3D
	var snap_for: Dictionary = zone.get_meta("snap_for", {})
	if point:
		point.transform = snap_for.get(part.get_meta("item", ""), Transform3D())
	zone.judge(part)
	if not part.is_installed:
		return false
	part.reparent(zone, true)
	# In its slot it goes where that goes. A kinematic body has a place of its
	# own in physics, and was put back there on every step of a drag.
	part.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	_touch()
	return true


## Why a zone turned a part away, in the missions' words.
func _why_not(part, zone) -> String:
	if zone.last_problem != "":
		return zone.last_problem
	if part.has_meta("cable") and part.part_type != zone.accepts \
			and part.get_meta("cable").get_meta("ends").any(func(e) -> bool: return e.part_type == zone.accepts):
		return "The %s takes the other end of this cable." % zone.display_name
	if part.part_type != zone.accepts:
		return "That's the %s. %s" % [zone.display_name, zone.hint]
	if not zone.is_unlocked():
		return zone.hint
	if part.part_type == &"ethernet" and _network_port_name(zone) == "LAN port":
		return "The router's LAN ports are all in use. Plug a switch into one: it gives you more."
	return "The %s is already in use." % zone.display_name


## A part came out of a port (pulled out by the hand, or let go when what it
## was in went away): it's back on the desk's own list.
func _on_part_removed(part, _zone) -> void:
	var home: Node = part.get_meta("cable") if part.has_meta("cable") else items_node
	if part.get_parent() != home:
		part.reparent(home, true)
	part.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	_touch()


## Sets a loose part down on the desk, upright, where it was let go (moved
## back onto the desk if it was dropped off the edge). Let go on top of
## something else, it goes to the nearest free place beside it: inside a
## bigger thing it couldn't be seen or picked up again.
func _set_down(part) -> void:
	var at := _on_desk(part, part.global_position)
	var others := _taken([part])
	if not DeskSpace.fits(DeskSpace.shape(part), at.origin, others):
		var spot = _free_place(part, at.origin)
		if spot != null:
			at = _on_desk(part, spot)
			if Vector2(at.origin.x - part.global_position.x, at.origin.z - part.global_position.z).length() > MOVED_FAR and menus.status.text == "":
				_say("There's no room there. It's in the nearest free place.")
		elif part.has_meta("picked_from"):
			at = part.get_meta("picked_from")
			_say("There's no room there.")
		else:
			# No room left at all: on top of what's there, where it can be seen.
			for box in others:
				var thing := AABB(part.global_position, Vector3.ZERO)
				if box.grow(0.01).intersects(thing.grow(0.01)):
					at.origin.y = maxf(at.origin.y, box.end.y + DeskSpace.stand(part))
	part.move_home(at)


## `part` standing on the desk at (or by the edge nearest) a point: its lowest
## point on the desk, not its origin (a graphics card's is 8 mm further up).
func _on_desk(part, at: Vector3) -> Transform3D:
	return Transform3D(Basis(), Vector3(clampf(at.x, -DESK_HALF.x, DESK_HALF.x), TABLE_TOP + DeskSpace.stand(part), clampf(at.z, -DESK_HALF.y, DESK_HALF.y)))


# ---------------------------------------------------------------- the multimeter

## What the multimeter reads on a part or a plug: {reads, means}, or {} when it
## has nothing to say.
func read_part(part: Node) -> Dictionary:
	return Meter.read(part, catalog.readings)


## The multimeter was let go: if that was on something it can test, the reading
## goes on its display, over the part and on the desk panel.
func _test_with(meter) -> bool:
	var aim := _aim_of(meter)
	var part: Node3D
	if aim.from != null:
		part = _seen_at(aim.from, (aim.point - aim.from).normalized(), meter)
	else:
		part = _part_at(aim.point, meter)
		# A hand on the strip is on the strip, whatever plug is next to it.
		for n in items():
			if n is GrabbablePart and n.part_type == &"power_strip" and DeskSpace.own_boxes(n).any(func(box: AABB) -> bool:
					return (n.global_transform * box).grow(ON_ITEM_MOUSE).has_point(aim.point)):
				part = n
	var reading := read_part(part) if part else {}
	if reading.is_empty():
		return false
	var display := meter.get_node_or_null("Display") as Label3D
	if display:
		display.text = reading.reads if reading.reads != "" else Meter.BLANK
	_sound(&"probe" if reading.reads != "" else &"wrong", part.global_position)
	_note("%s: %s\n%s" % [part.display_name, reading.reads if reading.reads != "" else "no reading", reading.means], _label_spot(part))
	return true


## What the player sees where the mouse points. A plug's grab box is much bigger
## than the plug, so it's easy to pick up; but the multimeter on an outlet must
## warn about the outlet, not read a plug that's near it on the screen.
func _seen_at(from: Vector3, direction: Vector3, meter) -> Node3D:
	var skip: Array[RID] = [meter.get_rid()]
	var near: Node3D = null
	while true:
		var part := _item_hit(from, direction, skip)
		if part == null:
			return near
		if not part.has_meta("cable") or DeskSpace.own_boxes(part).any(func(box: AABB) -> bool:
				return (part.global_transform * box).grow(DeskSpace.TOUCH).intersects_ray(from, direction) != null):
			return part
		if near == null:
			near = part
		skip.append(part.get_rid())
	return near


## The multimeter's screen, to show a reading on: its model's is blank glass.
func _add_display(part: Node3D) -> void:
	var glass := part.find_child("*_lcd", true, false) as MeshInstance3D
	if glass == null:
		return
	var box: AABB = WorldItem.relative(glass, part) * glass.get_aabb()
	var text := Label3D.new()
	text.name = "Display"
	text.text = Meter.BLANK
	text.font_size = 64
	text.outline_size = 0
	text.pixel_size = box.size.x * 0.0052
	text.modulate = MenuTheme.GLASS_TINT
	text.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), box.get_center() + Vector3(0, box.size.y * 0.5 + 0.0005, 0))
	part.add_child(text)


# ---------------------------------------------------------------- power

## The power supplies with their cord in the power strip.
func psus_with_mains() -> Array:
	return items().filter(func(n) -> bool: return n is GrabbablePart and n.part_type == &"psu" and WorldPower.has_mains(n))


## Switches on the build behind `psu`, and shows how it went on the monitor:
## the start-up lines and the desktop, or why it won't start.
func power_on(psu) -> Dictionary:
	_try(psu)
	_show_power(psu)
	return last_power


## Tries the build behind `psu`, without showing it.
func _try(psu) -> void:
	last_power = WorldPower.check(psu, catalog.power_on.get("checks", []))
	last_power.psu = psu
	powered[psu] = last_power.ok
	_said[psu] = last_power.says
	if last_power.failed == "ram":
		_beeps = last_power.board


## Power on: tries every build whose power supply has its cord in the strip.
func power_on_all() -> void:
	var psus := psus_with_mains()
	if psus.is_empty():
		_say("Nothing has power: plug a power cord from a power supply into the power strip.")
		return
	for psu in psus:
		_try(psu)
	_show_power(psus[-1])


## Shows how the PCs with power are doing on the monitor and the tools panel.
## One PC: its start-up, or why it won't start. Several share the monitor: how
## many start, and what's wrong with each that doesn't. `started` is the one
## that has just been switched on, or null when one was switched off.
func _show_power(started) -> void:
	var beeps := _beeps
	_beeps = null
	if powered.is_empty():
		monitor.turn_off()
		return
	if beeps and not _quiet:
		_beep(beeps)
	var psus := powered.keys()
	var dead := psus.filter(func(p) -> bool: return not powered[p])
	var lines := PackedStringArray()
	if psus.size() > 1 and not dead.is_empty():
		lines.append("%d of %d PCs start." % [psus.size() - dead.size(), psus.size()])
	for psu in dead:
		lines.append(("%s: " % _pc_name(psu, psus.find(psu)) if psus.size() > 1 else "") + _said[psu])
	if not lines.is_empty():
		monitor.show_message(lines)
		_say("\n".join(lines))
		return
	var boot := PackedStringArray(catalog.power_on.get("boot_lines", []))
	if started != null and not _quiet:
		monitor.play_boot(boot)
		_say("It boots!" if psus.size() == 1 else "All %d PCs start." % psus.size())
	elif not monitor.is_booting:
		monitor.show_desktop(boot[-1] if not boot.is_empty() else "", PackedStringArray())


## A PC that fails its memory test beeps, three long ones. The monitor plays
## them where it can; the text says it either way.
func _beep(board: Node3D) -> void:
	if monitor.has_method("beep"):
		monitor.beep(&"long")
		return
	_sound(&"post_beep_long", board.global_position)


## A sound nothing else would play, if the game has sound (the Sfx autoload).
func _sound(sound: StringName, at: Vector3) -> void:
	var sfx := get_node_or_null("/root/Sfx")
	if sfx:
		sfx.play(sound, at)


## Turns the fans and lights the lights of the parts that have power now, and
## stops the ones that lost it. Each part's own model only: what's snapped into
## it has its own say (a graphics card can be missing its cable). With no
## motherboard on, the hum of the fans stops too.
func _wake_parts() -> void:
	var board_on := false
	for n in items():
		if not n is GrabbablePart or n.part_type in [&"device", &"tool", &"power_strip"]:
			continue
		var on := Meter.has_power(n)
		board_on = board_on or (on and n.part_type == &"motherboard")
		if on == n.get_meta("has_power", false):
			continue
		n.set_meta("has_power", on)
		var look: Node = n.get_node("Mesh")
		if _fans:
			_fans.call("start" if on else "stop", look)
			drawing.forget(n)
		if _leds:
			_leds.call("on" if on else "off", look)
	var sfx := get_node_or_null("/root/Sfx")
	if sfx and not board_on:
		sfx.fans_stopped()


## Which PC a line is about: the motherboard is what tells them apart.
func _pc_name(psu, index: int) -> String:
	var board := WorldPower.board_of(psu)
	return "PC %d (%s)" % [index + 1, board.display_name if board else psu.display_name]


# ---------------------------------------------------------------- network

## The network devices in the world.
func devices() -> Array:
	return items().filter(func(n) -> bool: return n is GrabbablePart and n.part_type == &"device")


## The device inside a device item (its NetworkDevice).
static func device_of(item_node: Node) -> NetworkDevice:
	var look := item_node.get_node_or_null("Mesh")
	return look.get_child(0) as NetworkDevice if look and look.get_child_count() > 0 else null


## Rebuilds the graph from the devices and the Ethernet cables between them,
## and lights each port that a cable joins to another device.
func _update_network() -> void:
	var here := devices()
	var joined := []
	var looped := []
	for cable in items().filter(func(n) -> bool: return n.has_meta("ends")):
		var ends: Array = cable.get_meta("ends")
		if not ends.all(func(e) -> bool: return e.is_installed and e.part_type == &"ethernet"):
			continue
		var a = ends[0].installed_zone
		var b = ends[1].installed_zone
		var da := WorldPower.owner_of(a)
		var db := WorldPower.owner_of(b)
		if da and db and da != db and da.part_type == &"device" and db.part_type == &"device":
			joined.append([a, b, _port_id(da, a), _port_id(db, b)])
		elif da and da == db and da.part_type == &"device" and device_of(da).kind == "switch":
			looped.append([da, a, b])
	# A change to a PC build leaves the network as it was.
	if [here, joined, looped] == _network:
		return
	_network = [here, joined, looped]
	loops = looped.map(func(l) -> Node3D: return l[0])
	graph = NetworkGraph.new()
	var lit := {}
	for d in here:
		var nd := device_of(d)
		if nd:
			graph.add_device(d.get_meta("uid"), nd.kind)
	for link in joined:
		if graph.connect_ports(link[2], link[3]):
			lit[link[0]] = true
			lit[link[1]] = true
	_close_the_wan()
	# A switch's two ports light up on a cable from one to the other, too.
	for loop in looped:
		lit[loop[1]] = true
		lit[loop[2]] = true
	for d in here:
		var nd := device_of(d)
		if nd == null:
			continue
		for zone in WorldPower.ports(d):
			if nd.port_light(zone).is_lit != lit.has(zone):
				nd.set_port_state(zone, "up" if lit.has(zone) else "off")
		var shown = nd.screen()
		if shown and shown.has_method("show_desktop"):
			var reach := reachable_names(d)
			if reach.size() > SCREEN_NAMES:
				reach = reach.slice(0, SCREEN_NAMES - 1) + ["and %d more" % (reach.size() - SCREEN_NAMES + 1)]
			shown.show_desktop(d.display_name, PackedStringArray(["Network: " + (", ".join(reach) if not reach.is_empty() else "not connected")]))


## A router's WAN port only leads out: to the internet jack, or to another router
## that has it. Anything else there is on the wrong side: its light is on, but it
## isn't part of the home network, and Check network says so.
func _close_the_wan() -> void:
	_on_wan.clear()
	for link in graph.links:
		for ends in [[link.a, link.b], [link.b, link.a]]:
			var router := NetworkGraph.device_of(ends[0])
			var other := NetworkGraph.device_of(ends[1])
			if graph.devices[router] != "router" or NetworkGraph.port_name(ends[0]) != "wan" or graph.devices[other] in ["internet", "router"]:
				continue
			link.up = false
			if graph.devices[other] == "switch" and graph.reachable(other).any(func(id) -> bool: return graph.devices[id] == "router"):
				link.up = true
			else:
				_on_wan.append(other)


func _port_id(item_node: Node, zone: Node) -> String:
	return "%s:%s" % [item_node.get_meta("uid"), String(zone.name).to_lower()]


## Pings from one device to another: the devices the packets pass through,
## both ends included ([] when they can't reach each other).
func ping(from_item: Node, to_item: Node) -> Array:
	var path: Array = graph.path(from_item.get_meta("uid"), to_item.get_meta("uid"))
	return path.map(func(uid) -> String: return _name_of(item(uid)))


## The names of the devices a device reaches.
func reachable_names(from_item: Node) -> Array:
	return graph.reachable(from_item.get_meta("uid")).map(func(uid) -> String: return _name_of(item(uid)))


## Check network: pings between the devices, one line per pair. The panel has
## room for three lines, so it leads with what's wrong: how many fail, a hint
## when there's a usual reason, and one that fails.
func check_network() -> PackedStringArray:
	var lines := PackedStringArray()
	var list := devices()
	if list.size() < 2:
		lines.append("Spawn two network devices and join them with an Ethernet cable.")
		_say(lines[0])
		return lines
	var fail := []
	var longest := []
	for i in list.size():
		for j in range(i + 1, list.size()):
			var pair := "%s to %s" % [_name_of(list[i]), _name_of(list[j])]
			var path := ping(list[i], list[j])
			if path.is_empty():
				lines.append(pair + ": no reply")
				fail.append(pair)
			else:
				lines.append("%s: reply, via %s" % [pair, " › ".join(path)])
				if path.size() > longest.size():
					longest = path
	var says := PackedStringArray()
	if fail.is_empty():
		says.append("Every ping gets a reply (%d of %d)." % [lines.size(), lines.size()])
		says.append("The longest way: " + " › ".join(longest))
	else:
		says.append("%d of %d pings get no reply." % [fail.size(), lines.size()])
		if _jack_is_off_wan():
			says.append("The internet jack goes in a router's WAN port.")
		elif not _on_wan.is_empty():
			says.append("%s is in a router's WAN port. Use a LAN port." % _name_of(item(_on_wan[0])))
		fail.sort_custom(func(a, b) -> bool: return a.length() < b.length())
		if _on_wan.is_empty():
			says.append("No reply: %s%s" % [fail[0], ", and %d more" % (fail.size() - 1) if fail.size() > 1 else ""])
	_say("\n".join(says))
	return lines


## True when an internet jack is cabled to anything but a router's WAN port:
## its link light is on, but nothing gets to the internet.
func _jack_is_off_wan() -> bool:
	for link in graph.links:
		for ends in [[link.a, link.b], [link.b, link.a]]:
			if graph.devices.get(NetworkGraph.device_of(ends[0])) == "internet" and not ends[1].ends_with(":wan"):
				return true
	return false


## A device item is numbered by kind ("PC 2"), so pings can tell them apart.
func _number_device(part: GrabbablePart) -> void:
	if part.part_type != &"device":
		return
	var shown = device_of(part).screen() if device_of(part) else null
	if shown:
		shown.draw_only_changes()
	# The lowest number that's free: with PC 1 put away, the next PC is PC 1.
	var taken := devices().filter(func(d) -> bool: return d != part).map(func(d) -> String: return d.display_name)
	var number := 1
	while "%s %d" % [catalog.item(part.get_meta("item")).name, number] in taken:
		number += 1
	part.display_name = "%s %d" % [catalog.item(part.get_meta("item")).name, number]
	var nd := device_of(part)
	if nd:
		nd.display_name = part.display_name


# ---------------------------------------------------------------- changes

## Works the desk out again at the end of this frame. However much changes
## before then (a whole desk loading, a board with ten parts in it taken
## away), that's once.
func _refresh_soon() -> void:
	if _refresh_waiting or _loading:
		return
	_refresh_waiting = true
	_changed.call_deferred()


## After anything moves in or out: the network, the lights and the power.
func _changed() -> void:
	_refresh_waiting = false
	if not is_inside_tree() or is_queued_for_deletion():
		return
	refreshes += 1
	_mount_radiators()
	_update_network()
	# A CPU under its cooler stays put until the cooler comes off.
	for board in items().filter(func(n) -> bool: return n is GrabbablePart and n.part_type == &"motherboard"):
		var cooled := not WorldPower.installed(board, "cooler").is_empty()
		for zone in WorldPower.ports(board, "cpu"):
			zone.locked = cooled
	if not is_instance_valid(hovered) or hovered.is_queued_for_deletion():
		hover(null)
	else:
		hover_label.text = describe(hovered)
	_update_power()
	_wake_parts()
	_draw_desk()
	if _by_player:
		_look_for_notes()
	_by_player = false


func _draw_desk() -> void:
	if is_inside_tree():
		drawing.work_out([$Monitor] + $ToolRack.find_children("*", "RigidBody3D", false, false) + items())


## Starts each PC that was plugged in just now, or whose build changed (it
## works, it doesn't, or it's something else that's missing now), and forgets
## the ones that lost their power.
func _update_power() -> void:
	var now := psus_with_mains()
	var went_off := false
	for psu in powered.keys():
		if not is_instance_valid(psu) or not psu in now:
			powered.erase(psu)
			_said.erase(psu)
			went_off = true
	var started = null
	for psu in now:
		var result: Dictionary = WorldPower.check(psu, catalog.power_on.get("checks", []))
		if not powered.has(psu) or result.ok != powered[psu] or result.says != _said[psu]:
			_try(psu)
			started = psu
	if started != null or went_off:
		_show_power(started)


# ---------------------------------------------------------------- lab notes

## The notes this desk earns that the player hasn't had wait for their turn.
func _look_for_notes() -> void:
	if saves == null:
		return
	var had: Array = saves.activity("notes") + _notes_due.map(func(due) -> String: return due[0].id)
	for note in lab_notes:
		if not note.id in had:
			var over := LabNotes.earned(note, self)
			if over:
				_notes_due.append([note, over])


## Shows the next one, once nothing else is being said: not over a reading, and
## not while a PC is still starting.
func _show_next_note() -> void:
	if _notes_due.is_empty() or _note_left > 0.0 or monitor.is_booting:
		return
	var due: Array = _notes_due.pop_front()
	if is_instance_valid(due[1]) and due[1] in items():
		saves.mark("notes", due[0].id)
		_note("Lab note: " + due[0].text, _label_spot(due[1]))
		_note_up = due
		_count_notes()


func _count_notes() -> void:
	var had: Array = saves.activity("notes") if saves else []
	var found := lab_notes.filter(func(note) -> bool: return note.id in had).size()
	menus.count_notes(found, lab_notes.size(), saves == null or saves.setting("rewards", "show") == "show")
	tools_screen.wake()


# ---------------------------------------------------------------- saving

## The player changed the desk: it's worked out again, and saves itself in a
## moment.
func _touch() -> void:
	if _loading:
		return
	if _clear_asked > 0.0:
		_stop_asking()
	_refresh_soon()
	_touched = true
	_by_player = true
	_unsaved = true
	_save_in = AUTOSAVE_SECONDS


## Saves what isn't saved yet. The PlayerSession autoload calls it as the window
## closes or the player goes away (scripts/player_session.gd).
func save_if_changed() -> void:
	if _unsaved and is_inside_tree() and not is_queued_for_deletion():
		save_layout()


## The save changed under Open World: a sync brought the account's desk after
## this one opened. It replaces this one if nothing here has been touched. With
## something in the hand it waits: put back, that's still an untouched desk.
func _on_profile_changed() -> void:
	if saves == null or room.grabber.held:
		return
	if _touched or _leaving or _same_desk(saves.load_world_layout()):
		return
	_empty_desk()
	load_layout()


func _same_desk(other) -> bool:
	return JSON.stringify(other) == JSON.stringify(_last_saved)


## The layout to save: one {item, transform} per item, the transform as 12
## numbers (basis x, y, z, then the origin), as in the design plan §6. Phase 8
## adds, all optional: uid (the item's name in this layout), in {uid, port}
## for a part snapped into another, and ends [{transform, in}] for a cable's
## two plugs.
func layout() -> Array:
	var out := []
	for n in items():
		var entry := {"item": n.get_meta("item"), "uid": n.get_meta("uid"), "transform": _numbers(_place_to_save(n))}
		if n is GrabbablePart and n.is_installed:
			entry["in"] = _where(n)
		if n.has_meta("ends"):
			entry["ends"] = n.get_meta("ends").map(func(e) -> Dictionary:
				var end := {"transform": _numbers(_place_to_save(e))}
				if e.is_installed:
					end["in"] = _where(e)
				return end)
		out.append(entry)
	return out


func _where(part) -> Dictionary:
	var host := WorldPower.owner_of(part.installed_zone)
	return {"uid": host.get_meta("uid") if host else "", "port": String(part.installed_zone.name)}


## Where to save a part: where it is, or for one still in the hand, on the
## desk under it (it isn't there to hold it up next time).
func _place_to_save(part: Node3D) -> Transform3D:
	if part is GrabbablePart and part.is_held:
		return _on_desk(part, part.global_position)
	return part.global_transform


static func _numbers(t: Transform3D) -> Array:
	return [t.basis.x.x, t.basis.x.y, t.basis.x.z, t.basis.y.x, t.basis.y.y, t.basis.y.z,
		t.basis.z.x, t.basis.z.y, t.basis.z.z, t.origin.x, t.origin.y, t.origin.z].map(
		func(n: float) -> float: return snappedf(n, SAVE_STEP))


static func _transform(n) -> Variant:
	if typeof(n) != TYPE_ARRAY or n.size() != 12:
		return null
	if not n.all(func(x) -> bool: return typeof(x) in [TYPE_FLOAT, TYPE_INT] and is_finite(x)):
		return null
	var turn := Basis(Vector3(n[0], n[1], n[2]), Vector3(n[3], n[4], n[5]), Vector3(n[6], n[7], n[8]))
	# A part is never stretched or flat: numbers that say so are damage.
	return Transform3D(turn if absf(turn.determinant() - 1.0) < 0.1 else Basis(), Vector3(n[9], n[10], n[11]))


## A desk nobody touched is handed back just as it was loaded, not as it stands
## now (loading sets sunken and floating parts down): that isn't a change, and
## must not win over a newer desk from another headset.
func save_layout() -> void:
	_unsaved = false
	if saves:
		if _touched:
			_last_saved = layout()
		saves.save_world_layout(_last_saved)


## Save now: the desk as it is, without leaving.
func save_now() -> void:
	save_layout()
	_say("Saved.")


## Puts back what the saved layout has: the items first, then what's snapped
## and plugged in. Unknown items (a part since removed from the catalog) and
## broken entries are skipped, so an old save still loads; a v1 entry (no
## uid, in or ends) is a loose item, as it was.
func load_layout() -> void:
	if saves == null:
		return
	var loaded = saves.load_world_layout()
	_last_saved = loaded if typeof(loaded) == TYPE_ARRAY else []
	_undo.clear()
	_put_back(loaded)
	_quiet = true
	_changed()
	_quiet = false
	if _came_out != "":
		_say(_came_out)


## Puts back what Put away or Clear the desk took. A thing whose place is
## taken by now goes beside it. `plugs` were in it, [cable's uid, which end,
## where it was]: they go back in too, if they're still lying there.
func _restore(entries: Array, plugs: Array = []) -> void:
	var back := _put_back(entries)
	for plug in plugs:
		var cable := item(plug[0])
		var host := item(plug[2].uid)
		var end = cable.get_meta("ends")[plug[1]] if cable else null
		if end and host and not end.is_installed and not end.is_held:
			try_install(end, _port(host, plug[2].port))
	for n in back:
		for part in _loose_parts(n):
			_set_down(part)
	_touch()


## Makes the items of a saved layout, or part of one. Returns them.
func _put_back(loaded) -> Array:
	_loading = true
	var entries: Array = loaded.filter(func(e) -> bool: return typeof(e) == TYPE_DICTIONARY) if typeof(loaded) == TYPE_ARRAY else []
	for entry in entries:
		var uid := str(entry.get("uid", ""))
		if uid.begins_with("i") and uid.substr(1).is_valid_int():
			_count = maxi(_count, int(uid.substr(1)))
	var made := []
	for entry in entries:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var t = _transform(entry.get("transform", []))
		if t == null:
			continue
		var uid := str(entry.get("uid", ""))
		var n := place(str(entry.get("item", "")), t, uid if uid != "" and item(uid) == null else "")
		if n:
			made.append([n, entry])
	# What goes in where. A cooler waits for its CPU, so go round until
	# nothing more goes in.
	var waiting := []
	for pair in made:
		var n: Node3D = pair[0]
		if n.has_meta("ends"):
			var ends = pair[1].get("ends", [])
			if typeof(ends) != TYPE_ARRAY:
				continue
			for i in mini(ends.size(), 2):
				if typeof(ends[i]) != TYPE_DICTIONARY:
					continue
				var t = _transform(ends[i].get("transform", []))
				if t != null:
					n.get_meta("ends")[i].move_home(t)
				if typeof(ends[i].get("in")) == TYPE_DICTIONARY:
					waiting.append([n.get_meta("ends")[i], ends[i]["in"]])
		elif typeof(pair[1].get("in")) == TYPE_DICTIONARY:
			waiting.append([n, pair[1]["in"]])
	var progress := true
	while progress and not waiting.is_empty():
		progress = false
		for w in waiting.duplicate():
			var host := item(str(w[1].get("uid", "")))
			var zone = _port(host, str(w[1].get("port", ""))) if host else null
			if zone and try_install(w[0], zone):
				waiting.erase(w)
				progress = true
	# Everything else stands on the desk, wherever a damaged save (or one made
	# with a part in the hand) says it was.
	for pair in made:
		for part in _loose_parts(pair[0]):
			part.move_home(_on_desk(part, part.global_position))
	# What its slot turns away now (an old desk can have an NVMe drive in the
	# H110's SATA slot) comes out beside it, and the panel says why.
	_came_out = ""
	for w in waiting:
		var host := item(str(w[1].get("uid", "")))
		var zone = _port(host, str(w[1].get("port", ""))) if host else null
		if zone:
			_came_out = "%s is on the desk now. %s" % [w[0].display_name, _why_not(w[0], zone)]
			_set_down(w[0])
	_loading = false
	return made.map(func(pair) -> Node3D: return pair[0])


## A port of `host` itself by name, or null.
func _port(host: Node, port_name: String) -> Area3D:
	for zone in WorldPower.ports(host):
		if String(zone.name) == port_name:
			return zone
	return null


## "Back to menu": save the desk, then go back where Open World was opened from.
func leave() -> void:
	if _leaving:
		return
	_leaving = true
	save_if_changed()
	var target := MENU_SCENE
	if manager and manager.return_scene != "":
		target = manager.return_scene
	if manager:
		manager.open_scene(target)
	else:
		get_tree().change_scene_to_file.call_deferred(target)


# ---------------------------------------------------------------- labels

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and not pointer.in_vr and room.camera:
		var from: Vector3 = room.camera.project_ray_origin(event.position)
		hover(_item_hit(from, room.camera.project_ray_normal(event.position)))
	elif event is InputEventMouseButton and event.pressed and is_instance_valid(hovered) \
			and hovered.is_installed and hovered.installed_zone.locked:
		_note(COOLER_FIRST, hovered.global_position)


func _process(delta: float) -> void:
	_load_next()
	if pointer.in_vr and pointer.hand:
		hover(_item_hit(pointer.hand.global_position, -pointer.hand.global_transform.basis.z))
	if _clear_asked > 0.0:
		_clear_asked -= delta
		if _clear_asked <= 0.0:
			_stop_asking()
	if _unsaved:
		_save_in -= delta
		if _save_in <= 0.0:
			save_if_changed()
	if _note_left > 0.0:
		_note_left -= delta
		if _note_left <= 0.0:
			_hide_note()
	_show_next_note()
	if is_instance_valid(hovered):
		DeskLabel.place(hover_label, _label_spot(hovered), _laptop_camera())
		# A note and a name on top of each other can't be read: the note stays.
		var eye := get_viewport().get_camera_3d()
		hover_label.visible = not (note_label.visible and eye and DeskLabel.overlap(hover_label, note_label, eye))


## The item a ray points at, or null.
func _item_hit(from: Vector3, direction: Vector3, but: Array[RID] = []) -> Node3D:
	var query := PhysicsRayQueryParameters3D.create(from, from + direction * pointer.reach)
	query.exclude = but
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var part = hit.collider if hit else null
	return part if part is GrabbablePart and items_node.is_ancestor_of(part) else null


## Shows the name of what the pointer is on and what it connects to.
func hover(target: Node3D) -> void:
	# An item that was just taken away is null by now: its label goes too.
	if target == hovered and (target != null or not hover_label.visible):
		return
	hovered = target
	hover_label.visible = target != null
	if target:
		hover_label.text = describe(target)
		DeskLabel.place(hover_label, _label_spot(target), _laptop_camera())


## A part's name and what it connects to, for its label: the ports it has,
## or where it goes, and for a device, what it reaches.
func describe(part: Node3D) -> String:
	var lines := PackedStringArray([_name_of(part)])
	if part.has_meta("cable"):
		var cable: Node = part.get_meta("cable")
		lines[0] = catalog.item(cable.get_meta("item")).name
	var takes := _port_names(part)
	if not takes.is_empty():
		lines.append("Connects: " + ", ".join(takes))
	if part.has_meta("item") and catalog.item(part.get_meta("item")).has("use"):
		lines.append(catalog.item(part.get_meta("item")).use)
	var goes := _goes_into(part)
	if not goes.is_empty():
		lines.append("Goes into: " + ", ".join(goes))
	if part.is_installed:
		var host := WorldPower.owner_of(part.installed_zone)
		lines.append("In: %s, %s" % [_name_of(host), part.installed_zone.display_name] if host else "Plugged in")
		if part.installed_zone.locked:
			lines.append(COOLER_FIRST)
	if part.part_type == &"device":
		var reach := reachable_names(part)
		lines.append("Reaches: " + (", ".join(reach) if not reach.is_empty() else "nothing yet"))
	return "\n".join(lines)


## A part's own ports, counted by kind: "CPU socket, 4 memory slots".
func _port_names(part: Node) -> Array:
	var counts := {}
	var order := []
	for zone in WorldPower.ports(part):
		var n: String = zone.display_name if part.part_type != &"device" else _network_port_name(zone)
		if not counts.has(n):
			order.append(n)
		counts[n] = counts.get(n, 0) + 1
	return order.map(func(n) -> String: return n if counts[n] == 1 else "%d × %s" % [counts[n], n])


## A router's WAN port is the only way to the internet, so its ports say
## which they are; any other device's are all the same.
func _network_port_name(zone: Node) -> String:
	for kind in ["Wan", "Lan"]:
		if String(zone.name).begins_with(kind):
			return kind.to_upper() + " port"
	return "network port"


## The kinds of port a part goes into, from the port sets: those of its type
## whose own rule (an M.2 slot takes no SATA drive) doesn't refuse it.
func _goes_into(part) -> Array:
	var out := []
	for set_name in catalog.port_sets:
		for port in catalog.port_sets[set_name]:
			if port.accepts != String(part.part_type) or port.name in out:
				continue
			if port.has("compat") and Compatibility.check(port.compat, part.spec, []) != "":
				continue
			out.append(port.name)
	if part.part_type == &"ethernet" and out.is_empty():
		out.append("network port")
	return out


## "the RTX 5090", but "Switch 1": a numbered device's name is its own.
func _the(n: Node) -> String:
	return ("" if n is GrabbablePart and n.part_type == &"device" else "the ") + _name_of(n)


func _name_of(n: Node) -> String:
	if n == null:
		return ""
	if n.has_meta("ends"):
		return catalog.item(n.get_meta("item")).name
	return n.display_name if n is GrabbablePart else str(n.name)


## Just over the top of a part's grab box.
func _label_spot(part: Node3D) -> Vector3:
	var shape := part.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape and shape.shape is BoxShape3D:
		return shape.global_position + Vector3(0, (shape.shape as BoxShape3D).size.y * 0.5 + 0.05, 0)
	return part.global_position + Vector3(0, 0.08, 0)


## The camera a label has to stay in view of: the laptop's, which can't turn.
func _laptop_camera() -> Camera3D:
	return null if room.in_vr else room.camera


## Why a part didn't fit, over where it was let go, and on the tools panel.
## Also a reading, or a lab note.
func _note(text: String, at: Vector3) -> void:
	if not _note_up.is_empty():
		_notes_due.push_front(_note_up)
		_note_up = []
	note_label.text = text
	DeskLabel.place(note_label, at + Vector3(0, 0.1, 0), _laptop_camera())
	note_label.visible = true
	_note_left = maxf(NOTE_SECONDS, 2.0 + text.split(" ", false).size() / WORDS_PER_SECOND)
	_say(text)


func _hide_note() -> void:
	note_label.visible = false
	_note_left = 0.0
	_note_up = []


func _say(text: String) -> void:
	if menus:
		menus.say(text)
		tools_screen.wake()


## Gives an item a grab box around its look (or the boxes its data gives,
## for a hollow item like the case, so what's inside it can be reached).
func _fit_shape(part: Node3D, boxes: Array) -> void:
	if not boxes.is_empty():
		var turn: Basis = part.get_node("Mesh").transform.basis
		for i in boxes.size():
			var b: Array = boxes[i]
			var shape := CollisionShape3D.new()
			shape.name = "CollisionShape3D" if i == 0 else "CollisionShape3D%d" % i
			var bs := BoxShape3D.new()
			bs.size = abs(turn * Vector3(b[3], b[4], b[5]))
			shape.shape = bs
			shape.position = turn * Vector3(b[0], b[1], b[2])
			part.add_child(shape)
		return
	var n := 0
	for box in DeskSpace.own_boxes(part):
		var shape := CollisionShape3D.new()
		shape.name = "CollisionShape3D" if n == 0 else "CollisionShape3D%d" % n
		var bs := BoxShape3D.new()
		bs.size = box.size.max(Vector3(0.02, 0.01, 0.02))
		if part.part_type == &"motherboard":
			box.size.y = BOARD_GRAB
			bs.size.y = BOARD_GRAB
		shape.shape = bs
		shape.position = box.get_center()
		part.add_child(shape)
		n += 1


## A button on any of Open World's panels by name, or null.
func find_button(button_name: String) -> Button:
	for s in [screen, tools_screen, wrist_screen]:
		if s:
			var found := s.ui_root.find_child(button_name, true, false) as Button
			if found:
				return found
	return null


## The screen a control is on (for clicking it with the pointer).
func screen_of(control: Control):
	for s in [screen, tools_screen, wrist_screen]:
		if s and s.ui_root.is_ancestor_of(control):
			return s
	return null
