extends SceneTree
## Crop the five generated six-pose masters into aligned 64x64 game sheets.
## Run after importing art/noir_sources/thriller_character_0..4.png.

const MASTER := "res://art/noir_sources/thriller_character_%d.png"
const SPRITE := "res://assets/sprites/char_%d.png"
const AVATAR := "res://assets/ui/avatar_%d.png"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for look in range(5):
		var source := Image.new()
		var err := source.load(MASTER % look)
		if err != OK or source.get_width() % 6 != 0:
			push_error("Invalid six-frame character master %d: %s" % [look, err])
			quit(1)
			return
		var cell_width := source.get_width() / 6
		var cells: Array[Image] = []
		var bounds: Array[Rect2i] = []
		var tallest := 0
		for frame in range(6):
			var cell := source.get_region(Rect2i(frame * cell_width, 0, cell_width, source.get_height()))
			var used := cell.get_used_rect()
			if used.size.x <= 0 or used.size.y <= 0:
				push_error("Empty character frame %d:%d" % [look, frame])
				quit(1)
				return
			cells.append(cell)
			bounds.append(used)
			tallest = maxi(tallest, used.size.y)
		var scale_factor := 60.0 / float(tallest)
		var sheet := Image.create(384, 64, false, Image.FORMAT_RGBA8)
		sheet.fill(Color.TRANSPARENT)
		for frame in range(6):
			var figure := cells[frame].get_region(bounds[frame])
			var target := Vector2i(maxi(1, roundi(figure.get_width() * scale_factor)), maxi(1, roundi(figure.get_height() * scale_factor)))
			figure.resize(target.x, target.y, Image.INTERPOLATE_LANCZOS)
			if target.x > 60:
				push_error("Character frame too wide %d:%d" % [look, frame])
				quit(1)
				return
			sheet.blit_rect(figure, Rect2i(Vector2i.ZERO, target), Vector2i(frame * 64 + (64 - target.x) / 2, 63 - target.y))
		var sprite_path := ProjectSettings.globalize_path(SPRITE % look)
		if sheet.save_png(sprite_path) != OK:
			push_error("Could not save character sheet %d" % look)
			quit(1)
			return
		var bust_rect := bounds[0]
		bust_rect.size.y = roundi(bust_rect.size.y * 0.53)
		var bust := cells[0].get_region(bust_rect)
		var portrait_scale := minf(220.0 / bust.get_height(), 218.0 / bust.get_width())
		var portrait_size := Vector2i(roundi(bust.get_width() * portrait_scale), roundi(bust.get_height() * portrait_scale))
		bust.resize(portrait_size.x, portrait_size.y, Image.INTERPOLATE_LANCZOS)
		var avatar := Image.create(256, 256, false, Image.FORMAT_RGBA8)
		avatar.fill(Color("211d22"))
		avatar.fill_rect(Rect2i(5, 5, 246, 246), Color("b78d57"))
		avatar.fill_rect(Rect2i(12, 12, 232, 232), Color("384650"))
		avatar.blit_rect(bust, Rect2i(Vector2i.ZERO, portrait_size), Vector2i((256 - portrait_size.x) / 2, 244 - portrait_size.y))
		if avatar.save_png(ProjectSettings.globalize_path(AVATAR % look)) != OK:
			push_error("Could not save avatar %d" % look)
			quit(1)
			return
		print("CHARACTER %d six frames %s -> %s" % [look, source.get_size(), sprite_path])
	quit()
