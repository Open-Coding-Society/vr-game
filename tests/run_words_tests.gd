extends SceneTree
## One word for a job in the game: "level". A "lesson" is the page on OCS that has some
## of them. Looks for "mission", "adventure", and "lesson" anywhere but in "lesson on
## OCS", in everything a player can read: the data files, the scenes, and the sentences in the
## scripts. Ids, file names, save keys and what's sent to the server keep "mission",
## and every place left over is printed with the reason.
##
##   godot --headless --script res://tests/run_words_tests.gd

const ScriptErrors := preload("res://tests/script_errors.gd")
const MenuScene := preload("res://scenes/menus/menu.tscn")
const LocalSaveBackend := preload("res://scripts/save/local_save_backend.gd")
const SAVE := "user://test_words_save.json"

## Lines that only the console shows, for whoever works on the game.
const CONSOLE := ["push_error(", "push_warning(", "print(", "printerr(", "errors.append(", "_problem("]

var _errors := ScriptErrors.watch()
var _failures: Array[String] = []
var _old_word := RegEx.create_from_string("(?i)\\b(missions?|adventures?|lessons?(?! on OCS))\\b")
var _any_old_word := RegEx.create_from_string("(?i)(mission|adventure|lesson(?! on OCS))")
## Why something is left as it is -> how many times.
var _left := {}
## Sentences about a lesson on OCS.
var _lesson_on_ocs := []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_the_search_finds_what_it_should()
	_test_the_data_files()
	_test_the_scenes()
	_test_the_scripts()
	await _test_every_menu_page()
	print("\nWhere players read \"lesson\", which is the page on OCS:")
	for place in _lesson_on_ocs:
		print("  %s" % place)
	print("\nLeft with an old word, and why nobody reads it in the game:")
	for why in _left:
		print("  %4d  %s" % [_left[why].size(), why])
		var places := {}
		for place in _left[why]:
			places[place] = true
		print("        e.g. %s" % ", ".join(places.keys().slice(0, 4)))
	_errors.add_to(_failures)
	print("\n%s" % ("ALL PASSED" if _failures.is_empty() else "%d FAILED" % _failures.size()))
	quit(0 if _failures.is_empty() else 1)


func check(label: String, ok: bool, detail = "") -> void:
	print(("PASS  " if ok else "FAIL  ") + label + ("" if ok else "   [%s]" % str(detail)))
	if not ok:
		_failures.append(label)


func _leave(why: String, place: String) -> void:
	if not _left.has(why):
		_left[why] = []
	_left[why].append(place)


## Why nobody reads this text in the game, or "" when a player could.
func _not_read(text: String, line := "") -> String:
	if text.contains("res://") or text.contains("user://"):
		return "a file's path"
	if CONSOLE.any(func(c: String) -> bool: return line.contains(c)):
		return "a message for the console, not the screen"
	if not text.contains(" ") and text == text.to_lower():
		return "an id or key (saves, the server and the scenes use it)"
	return ""


## The strings of a script, each with its line: [text, line, number]. Comments are left out.
func _strings_in(code: String) -> Array:
	var out := []
	var lines := code.split("\n")
	for n in lines.size():
		var line := lines[n]
		var i := 0
		while i < line.length():
			var c := line[i]
			if c == "#":
				break
			if c == "\"" or c == "'":
				var text := ""
				i += 1
				while i < line.length() and line[i] != c:
					if line[i] == "\\":
						i += 1
					if i < line.length():
						text += line[i]
					i += 1
				out.append([text, line, n + 1])
			i += 1
	return out


func _files(folder: String, ending: String) -> Array:
	var out := []
	for d in DirAccess.get_directories_at(folder):
		out += _files(folder.path_join(d), ending)
	for f in DirAccess.get_files_at(folder):
		if f.ends_with(ending):
			out.append(folder.path_join(f))
	return out


func _test_the_search_finds_what_it_should() -> void:
	var code := "a.text = \"Mission done\"  # a mission\nb = \"next_mission\"\nc = tr('No %s missions yet.')\nd = \"No lessons yet\"\ne = \"Go back to your lesson on OCS.\"\nf = \"lesson_id\"\npush_error(\"no mission\")"
	var found := _strings_in(code).filter(func(s) -> bool: return _any_old_word.search(s[0]) != null)
	check("the search reads strings and not comments", found.map(func(s) -> String: return s[0]) == ["Mission done", "next_mission", "No %s missions yet.", "No lessons yet", "lesson_id", "no mission"], found)
	check("and tells what a player reads from ids and console lines", found.map(func(s) -> bool: return _not_read(s[0], s[1]) == "") == [true, false, true, true, false, false], found)


func _test_the_data_files() -> void:
	for path in _files("res://data", ".json"):
		var wrong := []
		var data = JSON.parse_string(FileAccess.get_file_as_string(path))
		check("%s can be read" % path.get_file(), data != null)
		_look(data, path.get_file(), wrong)
		check("%s: no old word in what players read" % path.get_file(), wrong.is_empty(), wrong)


func _look(value, at: String, wrong: Array) -> void:
	if value is Dictionary:
		for key in value:
			if key == "_comment":
				if _any_old_word.search(str(value[key])):
					_leave("a comment for whoever edits the file", at)
				continue
			if _any_old_word.search(key):
				_leave("an id or key (saves, the server and the scenes use it)", at + "/" + key)
			_look(value[key], at + "/" + key, wrong)
	elif value is Array:
		for i in value.size():
			_look(value[i], "%s/%d" % [at, i], wrong)
	elif value is String and _any_old_word.search(value):
		var why := _not_read(value)
		if why == "":
			wrong.append([at, value])
		else:
			_leave(why, at)


func _test_the_scenes() -> void:
	var wrong := []
	var words := RegEx.create_from_string("(?m)^(text|title|placeholder_text|tooltip_text|part_name|hint|name_text|lines|label)\\s*=\\s*(.*)$")
	var files := _files("res://scenes", ".tscn")
	for path in files:
		for found in words.search_all(FileAccess.get_file_as_string(path)):
			if _any_old_word.search(found.get_string(2)):
				wrong.append([path, found.get_string()])
	check("no old word in the texts of the %d scenes" % files.size(), files.size() > 40 and wrong.is_empty(), wrong)


func _test_the_scripts() -> void:
	var wrong := []
	var files := _files("res://scripts", ".gd")
	for path in files:
		for s in _strings_in(FileAccess.get_file_as_string(path)):
			if s[0].contains("lesson on OCS"):
				_lesson_on_ocs.append("%s:%d  %s" % [path.trim_prefix("res://"), s[2], s[0]])
			if _any_old_word.search(s[0]) == null:
				continue
			var why := _not_read(s[0], s[1])
			var place := "%s:%d" % [path.trim_prefix("res://"), s[2]]
			if why == "":
				wrong.append([place, s[0]])
			else:
				_leave(why, place)
	check("no old word in the sentences of the %d scripts" % files.size(), files.size() > 40 and wrong.is_empty(), wrong)


## The menu as it's really drawn, for a new player and for one who has finished everything.
func _test_every_menu_page() -> void:
	var saves := root.get_node("SaveService")
	for f in [SAVE, SAVE + ".bak", SAVE + ".tmp"]:
		DirAccess.remove_absolute(f)
	saves.use_backend(LocalSaveBackend.new(SAVE))
	var menu: Node3D = MenuScene.instantiate()
	root.add_child(menu)
	await process_frame
	for who in ["a new player", "somebody who has done it all"]:
		if who != "a new player":
			for chapter in ["irl", "cloud"]:
				for task in menu.story.tasks_of(chapter):
					if task.mission != "":
						saves.record_task_result(task.mission, 100, 60, 1, "story", chapter)
						saves.record_task_result(task.mission, 100, 60, 1)
		var wrong := []
		var texts := 0
		var pages := ["home", "login", "modes", "free_play:computer", "free_play:cloud", "story", "roadmap:irl", "roadmap:cloud", "settings", "assigned", "desk_lineup", "troubleshoot"]
		for spec in pages:
			var bits: PackedStringArray = spec.split(":")
			menu.show_page(bits[0], bits[1] if bits.size() > 1 else "")
			await process_frame
			for node in menu.screen.ui_root.find_children("*", "Control", true, false):
				if not (node is Label or node is Button or node is LineEdit):
					continue
				var text: String = node.text if not node is LineEdit else node.placeholder_text
				texts += 1 if text != "" else 0
				if _old_word.search(text):
					wrong.append([spec, text])
		check("the menu's pages for %s: no old word in %d texts" % [who, texts], texts > 100 and wrong.is_empty(), wrong if texts > 100 else texts)
	menu.queue_free()
	for f in [SAVE, SAVE + ".bak", SAVE + ".tmp"]:
		DirAccess.remove_absolute(f)
