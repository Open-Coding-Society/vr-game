extends SceneTree
## Makes Open World's tile pictures (ui/images/part_<id>.png) from the OCS
## team's own model renders (models/ocs/<model>/<model>_thumbnail.png), one
## for every item in data/parts_catalog.json that has a render:
##
##   godot --headless --path . --script res://tools/make_part_images.gd
##
## The renders are 1024² squares, too big to load 45 of on the Quest, so each
## is scaled down to the tile's height and widened to the tile's shape by
## carrying each row's edge colour out to the sides (the render's own soft
## grey), so nothing is cropped and there's no seam. Run it again after a
## model's render changes; models/ocs itself is never touched.

const PartsCatalog := preload("res://scripts/parts/parts_catalog.gd")

## The picture's size: a 3:1 strip, as the tiles show it.
const HEIGHT := 128
const WIDTH := 384


func _initialize() -> void:
	var catalog = PartsCatalog.shared()
	var made := 0
	var missing := []
	for id in catalog.items:
		var model: String = catalog.items[id].get("model", id)
		var source := ProjectSettings.globalize_path("res://models/ocs/%s/%s_thumbnail.png" % [model, model])
		var render := Image.load_from_file(source) if FileAccess.file_exists(source) else null
		if render == null:
			missing.append(id)
			continue
		render.convert(Image.FORMAT_RGBA8)
		render.resize(HEIGHT, HEIGHT, Image.INTERPOLATE_LANCZOS)
		var strip := Image.create(WIDTH, HEIGHT, false, Image.FORMAT_RGBA8)
		var left := (WIDTH - HEIGHT) / 2
		for y in HEIGHT:
			var edge_l := render.get_pixel(0, y)
			var edge_r := render.get_pixel(HEIGHT - 1, y)
			for x in WIDTH:
				if x < left:
					strip.set_pixel(x, y, edge_l)
				elif x >= left + HEIGHT:
					strip.set_pixel(x, y, edge_r)
				else:
					strip.set_pixel(x, y, render.get_pixel(x - left, y))
		strip.save_png(ProjectSettings.globalize_path("res://ui/images/part_%s.png" % id))
		made += 1
	print("made %d part pictures%s" % [made, "" if missing.is_empty() else "; no render for " + ", ".join(missing)])
	quit()
