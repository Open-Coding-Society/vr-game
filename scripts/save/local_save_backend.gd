extends RefCounted
## Keeps the save on this device, as one JSON file (user://ocsvr_save.json).
##
## SaveService talks to a backend through two calls, load_data() and
## save_data(). This one is the local file; the OCS account's copy is kept in
## step with it by cloud_sync.gd, so nothing else in the game changes.
##
## Beside the save there can be:
## - .tmp: a save being written. A whole one left behind (the game was closed
##   just then) is the newest save there is.
## - .bak: the save before this one, for when the save itself is damaged.
## - .bad: a save that couldn't be read, kept so nothing is silently lost.

const DEFAULT_PATH := "user://ocsvr_save.json"

var path := DEFAULT_PATH


func _init(save_path := DEFAULT_PATH) -> void:
	path = save_path


## The saved data, or {} when there is none yet: a whole .tmp first, then the
## save, then the one before it. With no save and no .tmp there's nothing to
## recover (somebody deleted the save), so a .bak alone isn't brought back.
func load_data() -> Dictionary:
	var writing := path + ".tmp"
	if not FileAccess.file_exists(path) and not FileAccess.file_exists(writing):
		return {}
	var data := _read(writing)
	if not data.is_empty():
		_put_in_place(writing)
		return data
	data = _read(path)
	if not data.is_empty():
		return data
	if FileAccess.file_exists(path):
		push_warning("Save file %s can't be read; kept as %s.bad" % [path, path])
		DirAccess.copy_absolute(path, path + ".bad")
	return _read(path + ".bak")


## What's here now, or {}, changing nothing.
func peek() -> Dictionary:
	for file in [path + ".tmp", path, path + ".bak"]:
		var data := _read(file)
		if not data.is_empty():
			return data
	return {}


## Takes the file away, and what's kept of it. Another program can have it open (a
## virus scan): then it's emptied, so nothing in it comes back.
func clear() -> void:
	drop_backup()
	if FileAccess.file_exists(path) and DirAccess.remove_absolute(path) != OK:
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file:
			file.store_string("{}")


## Writes the data. It goes to a .tmp file first, checked, and only then takes
## the place of the old save, which stays as .bak: whenever the game is closed,
## one whole save is on the disk. True when saved.
func save_data(data: Dictionary) -> bool:
	var writing := path + ".tmp"
	var file := FileAccess.open(writing, FileAccess.WRITE)
	if file == null:
		push_warning("Can't write the save to %s (error %d)" % [writing, FileAccess.get_open_error()])
		return false
	var text := JSON.stringify(data, "  ")
	var written := file.store_string(text)
	file.flush()
	written = written and file.get_error() == OK and file.get_length() == text.to_utf8_buffer().size()
	file.close()
	if not written:
		# A full disk: the old save stays as it was.
		push_warning("Can't write the save to %s: is the disk full?" % writing)
		DirAccess.remove_absolute(writing)
		return false
	return _put_in_place(writing)


## A whole .tmp becomes the save, and the save becomes the .bak.
func _put_in_place(writing: String) -> bool:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path + ".bak")
		if DirAccess.rename_absolute(path, path + ".bak") != OK:
			DirAccess.remove_absolute(path)
	return DirAccess.rename_absolute(writing, path) == OK


## Forgets the save before this one, once it mustn't come back.
func drop_backup() -> void:
	DirAccess.remove_absolute(path + ".bak")


## A file's data, or {} when it isn't there or isn't a whole save.
static func _read(file_path: String) -> Dictionary:
	if not FileAccess.file_exists(file_path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(file_path)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {}
	return json.data
