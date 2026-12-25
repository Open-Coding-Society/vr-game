extends RefCounted
## Settings' "Sound volume" row: a slider from 0 (silent) to 100.
##
## The sound changes as it slides (the Sfx autoload's bus, scripts/audio/
## sfx.gd); letting go saves it through SaveService (setting "volume", text
## like "70", as desk height is kept) and plays a click at the new level. It
## is saved once per slide, not on every step, so a slide doesn't write the
## save file (and send it to the account) dozens of times.
##
## The headset's pointer can leave the screen mid-slide and let go out there,
## where the screen never hears the release. The slide ends (and saves) as
## the pointer leaves instead (the screen sends it off to (-100, -100)), so
## the slider doesn't stay stuck to the pointer.

const MenuTheme := preload("res://scripts/ui/menu_theme.gd")
const Sfx := preload("res://scripts/audio/sfx.gd")

const TITLE := "Sound volume"
const HELP := "Clicks, snaps and the PC starting up. Slide to 0 for silence."
## How far outside the slider (pixels) the pointer can stray mid-slide.
const STRAY := 160.0

static var _knob: Texture2D


## The row, with the slider at the saved volume.
static func make(saves, sfx) -> Control:
	var row := HBoxContainer.new()
	row.name = "SettingRow_volume"
	row.add_theme_constant_override("separation", 20)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := MenuTheme.label(TITLE, MenuTheme.SIZE_BODY + 4)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	text.add_child(title)
	var help := MenuTheme.label(HELP, MenuTheme.SIZE_SMALL, MenuTheme.MUTED)
	help.name = "VolumeHelp"
	text.add_child(help)
	row.add_child(text)
	var slider := slider_at(roundi(Sfx.saved_volume(saves) * 100.0))
	row.add_child(slider)
	var value := MenuTheme.label(percent_text(slider.value), MenuTheme.SIZE_BODY)
	value.name = "VolumeValue"
	value.autowrap_mode = TextServer.AUTOWRAP_OFF
	value.custom_minimum_size = Vector2(110, 0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(value)
	slider.set_meta("dragging", false)
	slider.value_changed.connect(func(v: float) -> void:
		value.text = percent_text(v)
		if sfx:
			sfx.set_volume(v / 100.0)
		if not slider.get_meta("dragging"):
			_save(slider, saves, sfx, text))
	slider.drag_started.connect(func() -> void: slider.set_meta("dragging", true))
	var end_slide := func() -> void:
		if slider.get_meta("dragging"):
			slider.set_meta("dragging", false)
			_save(slider, saves, sfx, text)
	slider.drag_ended.connect(end_slide.unbind(1))
	slider.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseMotion and slider.get_meta("dragging") \
				and not slider.get_global_rect().grow(STRAY).has_point(event.global_position):
			# Hiding the slider makes it and the screen let go (the
			# pointer's last move is ignored), then the slide ends here.
			slider.accept_event()
			slider.hide()
			slider.show()
			end_slide.call())
	return row


## "70%", or "Off" at 0.
static func percent_text(v: float) -> String:
	return "Off" if v <= 0.0 else "%d%%" % roundi(v)


## The slider itself: a thick track and a big knob, easy to hit with a ray.
static func slider_at(percent: int) -> HSlider:
	var slider := HSlider.new()
	slider.name = "VolumeSlider"
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 5
	slider.value = clampi(percent, 0, 100)
	slider.custom_minimum_size = Vector2(520, 80)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.focus_mode = Control.FOCUS_NONE
	# The wheel and thumbstick scroll the settings list, not the volume.
	slider.scrollable = false
	var track := MenuTheme.box(MenuTheme.SURFACE_PRESSED, Color(0, 0, 0, 0), MenuTheme.RADIUS_PILL, 0)
	track.content_margin_top = 7
	track.content_margin_bottom = 7
	var filled := MenuTheme.box(MenuTheme.ACCENT, Color(0, 0, 0, 0), MenuTheme.RADIUS_PILL, 0)
	filled.content_margin_top = 7
	filled.content_margin_bottom = 7
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", filled)
	slider.add_theme_stylebox_override("grabber_area_highlight", filled)
	for icon in ["grabber", "grabber_highlight", "grabber_disabled"]:
		slider.add_theme_icon_override(icon, knob())
	return slider


## A round white knob, drawn once.
static func knob() -> Texture2D:
	if _knob == null:
		var size := 44
		var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
		var middle := (size - 1) / 2.0
		for y in size:
			for x in size:
				var edge := clampf(middle - Vector2(x - middle, y - middle).length(), 0.0, 1.0)
				image.set_pixel(x, y, Color(MenuTheme.PRIMARY, edge))
		_knob = ImageTexture.create_from_image(image)
	return _knob


## Saves it, and says so where the help was, as Settings' other rows do.
static func _save(slider: HSlider, saves, sfx, text: Control) -> void:
	if saves:
		saves.set_setting(Sfx.SETTING, str(roundi(slider.value)))
	var under := text.get_child(1)
	text.remove_child(under)
	under.queue_free()
	var note := MenuTheme.done_tag("Saved: %s %s" % [TITLE, percent_text(slider.value)])
	note.name = "SavedNote"
	note.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	text.add_child(note)
	if sfx:
		sfx.play(&"click")
