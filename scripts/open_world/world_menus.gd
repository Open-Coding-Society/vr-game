extends RefCounted
## Open World's panels (Phase 8), all on 3D screens (MenuScreen3D) with the
## one pointer, in the Phase 6 glass look (menu_theme.gd):
##
## - The spawn panel by the desk: a rail of categories on the left, and the
##   chosen category's tiles (picture, name, tier). The categories and every
##   tile come from data/parts_catalog.json.
## - The desk tools panel: undo, put away the last thing held, clear the desk
##   (it asks first), save now, power on, check the network, Back to menu, and a line saying what just
##   happened (why a part didn't fit, "Saved").
## - The wrist menu (headset only): a small panel on the off hand for quick
##   spawning, a category at a time.

const MenuTheme := preload("res://scripts/ui/menu_theme.gd")
const PartsCatalog := preload("res://scripts/parts/parts_catalog.gd")

## The desk tools panel's buttons in order: [node name, text, action name].
## Undo and Clear the desk are kept apart, so one isn't pressed for the other.
const TOOLS := [
	["UndoSpawn", "Undo", "undo"],
	["PutAway", "Put away", "away"],
	["PowerOn", "Power on", "power"],
	["CheckNetwork", "Check network", "network"],
	["SaveNow", "Save now", "save"],
	["ClearDesk", "Clear the desk", "clear"],
	["BackToMenu", "Back to menu", "back"],
]
const TOOL_COLUMNS := 3

## A category's tiles came up, on the spawn panel or the wrist menu.
signal category_shown(id)

var catalog
## The category showing on the spawn panel and on the wrist menu.
var category := ""
var wrist_category := ""
## The tools panel's status line.
var status: Label
## How many lab notes the player has found, on the desk panel.
var notes: Label

var _clear: Button
var _rail: Dictionary = {}
var _pages: Dictionary = {}
var _heading: Label
var _wrist_title: Label
var _wrist_grid: GridContainer
var _on_spawn: Callable


func _init(the_catalog, on_spawn: Callable) -> void:
	catalog = the_catalog
	_on_spawn = on_spawn


## The spawn panel: the rail and one page of tiles per category.
func build_spawn(root: Control) -> void:
	var frame := MenuTheme.panel()
	frame.name = "Page_open_world"
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", MenuTheme.SPACE_LG)
	frame.add_child(row)
	var rail := VBoxContainer.new()
	rail.name = "Categories"
	rail.custom_minimum_size = Vector2(MenuTheme.WORLD_RAIL_WIDTH, 0)
	rail.add_theme_constant_override("separation", MenuTheme.SPACE_XS)
	rail.add_child(MenuTheme.label("Open World", MenuTheme.SIZE_HEADING))
	row.add_child(rail)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", MenuTheme.SPACE_SM)
	_heading = MenuTheme.label("", MenuTheme.SIZE_BODY)
	column.add_child(_heading)
	column.add_child(MenuTheme.label("Spawn a part, then snap it in or plug it in. Point at anything to see what it connects to.",
		MenuTheme.SIZE_CAPTION, MenuTheme.MUTED))
	var scroll := MenuTheme.scroll()
	scroll.name = "SpawnList"
	var pages := VBoxContainer.new()
	pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(pages)
	column.add_child(scroll)
	row.add_child(column)
	for c in catalog.categories:
		var ids: Array = catalog.in_category(c.id)
		if ids.is_empty():
			continue
		var grid := GridContainer.new()
		grid.name = "Category_" + c.id
		grid.columns = MenuTheme.WORLD_COLUMNS
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", MenuTheme.SPACE_SM)
		grid.add_theme_constant_override("v_separation", MenuTheme.SPACE_SM)
		for id in ids:
			var entry: Dictionary = catalog.item(id)
			var tile := MenuTheme.part_tile("Spawn_" + id, "part_" + id, entry.name,
				PartsCatalog.TIER_NAMES.get(entry.get("tier", ""), ""))
			tile.pressed.connect(_on_spawn.bind(id))
			_grow_to_fit(tile)
			grid.add_child(tile)
		pages.add_child(grid)
		_pages[c.id] = grid
	root.add_child(frame)
	_fill_rail(rail)
	show_category(catalog.categories[0].id if not catalog.categories.is_empty() else "")


## A tile with a two-line name grows, so its tier stays inside it.
func _grow_to_fit(tile: Button) -> void:
	var inside := tile.get_child(0) as Control
	var fit := func() -> void:
		tile.custom_minimum_size.y = maxf(MenuTheme.WORLD_TILE_HEIGHT, inside.get_combined_minimum_size().y + MenuTheme.SPACE_SM * 2)
	inside.minimum_size_changed.connect(fit)


## Shows a category's tiles, and marks it on the rail.
func show_category(id: String) -> void:
	if not _pages.has(id):
		return
	category = id
	for c in _pages:
		_pages[c].visible = c == id
	_heading.text = catalog.category_name(id)
	category_shown.emit(id)
	var rail: Node = _rail.values()[0].get_parent() if not _rail.is_empty() else null
	if rail:
		_fill_rail(rail)


func _fill_rail(rail: Node) -> void:
	for b in _rail.values():
		rail.remove_child(b)
		b.queue_free()
	_rail.clear()
	for c in catalog.categories:
		if not _pages.has(c.id):
			continue
		var b := MenuTheme.nav_item("Tab_" + c.id, c.name, c.id == category)
		# A little lower than the menus' tabs: six have to fit.
		b.custom_minimum_size.y = MenuTheme.WRIST_BUTTON_HEIGHT
		for state in ["normal", "hover", "pressed"]:
			var style := b.get_theme_stylebox(state).duplicate() as StyleBox
			style.content_margin_top = MenuTheme.SPACE_XS
			style.content_margin_bottom = MenuTheme.SPACE_XS
			b.add_theme_stylebox_override(state, style)
		b.pressed.connect(show_category.bind(c.id))
		rail.add_child(b)
		_rail[c.id] = b


## The desk tools panel. `actions` maps each action name in TOOLS to what it
## does.
func build_tools(root: Control, actions: Dictionary) -> void:
	var frame := MenuTheme.panel()
	frame.add_theme_stylebox_override("panel", MenuTheme.box(MenuTheme.CLEAR, MenuTheme.CLEAR, MenuTheme.RADIUS, MenuTheme.SPACE_LG))
	frame.name = "Page_desk_tools"
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", MenuTheme.SPACE_SM)
	frame.add_child(column)
	var top := HBoxContainer.new()
	var title := MenuTheme.label("Desk", MenuTheme.SIZE_BODY)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	notes = MenuTheme.label("", MenuTheme.SIZE_CAPTION, MenuTheme.MUTED)
	notes.name = "LabNotes"
	notes.visible = false
	# Beside the title it has no width of its own to wrap in.
	notes.autowrap_mode = TextServer.AUTOWRAP_OFF
	top.add_child(notes)
	column.add_child(top)
	var grid := GridContainer.new()
	grid.columns = TOOL_COLUMNS
	grid.add_theme_constant_override("h_separation", MenuTheme.SPACE_SM)
	grid.add_theme_constant_override("v_separation", MenuTheme.SPACE_SM)
	for tool in TOOLS:
		var b := MenuTheme.compact_button(tool[1])
		b.name = tool[0]
		if actions.has(tool[2]):
			b.pressed.connect(actions[tool[2]])
		if tool[0] == "ClearDesk":
			_clear = b
		grid.add_child(b)
	column.add_child(grid)
	status = MenuTheme.label("Your desk saves itself.", MenuTheme.SIZE_CAPTION, MenuTheme.MUTED)
	status.name = "Status"
	status.size_flags_vertical = Control.SIZE_EXPAND_FILL
	status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	column.add_child(status)
	root.add_child(frame)


## The wrist menu: a category name between ‹ and ›, and that category's items.
func build_wrist(root: Control) -> void:
	var frame := PanelContainer.new()
	frame.name = "Page_wrist"
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.add_theme_stylebox_override("panel", MenuTheme.box(MenuTheme.CLEAR, MenuTheme.CLEAR, MenuTheme.RADIUS, MenuTheme.SPACE_MD))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", MenuTheme.SPACE_XS)
	frame.add_child(column)
	var top := HBoxContainer.new()
	var back := MenuTheme.quiet_button("‹")
	back.name = "WristPrev"
	back.custom_minimum_size = Vector2(MenuTheme.WRIST_BUTTON_HEIGHT, MenuTheme.WRIST_BUTTON_HEIGHT)
	back.pressed.connect(func() -> void: _step_wrist(-1))
	top.add_child(back)
	_wrist_title = MenuTheme.label("", MenuTheme.SIZE_SMALL)
	_wrist_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wrist_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_wrist_title)
	var next := MenuTheme.quiet_button("›")
	next.name = "WristNext"
	next.custom_minimum_size = back.custom_minimum_size
	next.pressed.connect(func() -> void: _step_wrist(1))
	top.add_child(next)
	column.add_child(top)
	var scroll := MenuTheme.scroll()
	scroll.name = "WristList"
	_wrist_grid = GridContainer.new()
	_wrist_grid.columns = MenuTheme.WRIST_COLUMNS
	_wrist_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wrist_grid.add_theme_constant_override("h_separation", MenuTheme.SPACE_XS)
	_wrist_grid.add_theme_constant_override("v_separation", MenuTheme.SPACE_XS)
	scroll.add_child(_wrist_grid)
	column.add_child(scroll)
	root.add_child(frame)
	show_wrist(catalog.categories[0].id if not catalog.categories.is_empty() else "")


## Shows a category on the wrist menu.
func show_wrist(id: String) -> void:
	if _wrist_grid == null or catalog.in_category(id).is_empty():
		return
	wrist_category = id
	category_shown.emit(id)
	_wrist_title.text = catalog.category_name(id)
	for b in _wrist_grid.get_children():
		_wrist_grid.remove_child(b)
		b.queue_free()
	for item_id in catalog.in_category(id):
		var b := MenuTheme.compact_button(catalog.item(item_id).name)
		b.name = "Wrist_" + item_id
		b.pressed.connect(_on_spawn.bind(item_id))
		_wrist_grid.add_child(b)


func _step_wrist(step: int) -> void:
	var ids: Array = catalog.categories.map(func(c) -> String: return c.id).filter(func(id) -> bool:
		return not catalog.in_category(id).is_empty())
	if ids.is_empty():
		return
	show_wrist(ids[posmod(ids.find(wrist_category) + step, ids.size())])


## Clear the desk's button while it waits for the second press.
func ask_to_clear(asking: bool) -> void:
	if _clear:
		_clear.text = "Yes, clear it" if asking else "Clear the desk"


## "Lab notes: 2 of 6". Nothing shows before the first one, so they stay a
## surprise.
func count_notes(found: int, total: int, show: bool) -> void:
	if notes:
		notes.text = "Lab notes: %d of %d" % [found, total]
		notes.visible = show and found > 0


## Says what just happened on the tools panel's status line.
func say(text: String) -> void:
	if status:
		status.text = text
