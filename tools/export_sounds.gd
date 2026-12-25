extends SceneTree
## Writes every sound the game makes (scripts/audio/sfx.gd) to a folder as .wav
## files, to listen to them or measure them. The game has no use for the files.
##
##   godot --headless --script res://tools/export_sounds.gd -- <folder>

const Sfx := preload("res://scripts/audio/sfx.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("Say which folder: -- <folder>")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(args[0])
	for sound in Sfx.RECIPES:
		var stream := Sfx.build(Sfx.RECIPES[sound], Sfx.RATES.get(sound, Sfx.MIX_RATE), sound in Sfx.LOOPS)
		stream.save_to_wav(args[0].path_join(sound + ".wav"))
	print("%d sounds in %s" % [Sfx.RECIPES.size(), args[0]])
	quit()
