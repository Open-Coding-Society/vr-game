extends VBoxContainer
## A keyboard on the menu panel (Phase 16), for typing a user ID and password
## in the headset, where there's no keyboard to type on. Every key is a menu
## button, so the pointer presses it like any other; on a laptop the real
## keyboard works too. It types into `target`, the field last pointed at.

const MenuTheme := preload("res://scripts/ui/menu_theme.gd")

const LETTERS := ["1234567890", "qwertyuiop", "asdfghjkl", "zxcvbnm"]
## Every symbol a real keyboard has: the password rule asks for one of the
## first row's, ` or ~ (vr-backend model/user.py), and a password may have any.
## Ten a row at most, as the letters have, so the keys stay where they were.
const SYMBOLS := ["!@#$%^&*()", "-_=+.,:;?|", "/\\'\"<>~`", "[]{}"]

## The field the keys type into.
var target: LineEdit
var shifted := false
var symbols := false


func _ready() -> void:
	add_theme_constant_override("separation", MenuTheme.SPACE_XS)
	_build()


## Types one character into the target.
func type(text: String) -> void:
	if target == null:
		return
	_delete_selection()
	target.insert_text_at_caret(text.to_upper() if shifted else text)
	target.text_changed.emit(target.text)
	if shifted:
		shifted = false
		_build()


func backspace() -> void:
	if target and target.text != "":
		var at := target.caret_column
		if _delete_selection():
			target.text_changed.emit(target.text)
		elif at > 0:
			target.text = target.text.substr(0, at - 1) + target.text.substr(at)
			target.caret_column = at - 1
			target.text_changed.emit(target.text)


## True when there was one. The field would keep it marked: the next key would then
## delete what has just been typed.
func _delete_selection() -> bool:
	if not target.has_selection():
		return false
	target.delete_text(target.get_selection_from_column(), target.get_selection_to_column())
	target.deselect()
	return true


func _build() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	for row_keys in (SYMBOLS if symbols else LETTERS):
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", MenuTheme.SPACE_XS)
		for c in row_keys:
			var shown: String = c.to_upper() if shifted and not symbols else c
			row.add_child(_key("Key_%d" % c.unicode_at(0), shown, type.bind(c)))
		add_child(row)
	var last := HBoxContainer.new()
	last.alignment = BoxContainer.ALIGNMENT_CENTER
	last.add_theme_constant_override("separation", MenuTheme.SPACE_XS)
	last.add_child(_key("KeyShift", "Shift", func() -> void:
		shifted = not shifted
		_build(), 2))
	last.add_child(_key("KeySymbols", "abc" if symbols else "#+=", func() -> void:
		symbols = not symbols
		_build(), 2))
	last.add_child(_key("KeySpace", "Space", type.bind(" "), 2))
	last.add_child(_key("KeyBackspace", "Delete", backspace, 2))
	add_child(last)


func _key(key_name: String, text: String, on_press: Callable, wide := 1) -> Button:
	var b := MenuTheme.compact_button(text)
	b.name = key_name
	b.custom_minimum_size = Vector2(MenuTheme.KEY_SIZE * wide, MenuTheme.KEY_SIZE)
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(on_press)
	return b
