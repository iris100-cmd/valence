extends SceneTree
## The cast sheet: all ten as people (render/paint/people.gd), drawn large -
## standing, running, rising, and mid-swing - for looking at the designs
## (render/look.gd) away from the game, where they're 40px tall.
##
##   godot --path game -s res://dev/cast.gd --quit-after 600
##
## (with a window: the headless renderer draws nothing). Writes
## build/cast.png beside the repository's other pictures.

const Sim := preload("res://core/sim/sim.gd")
const Canvas2D := preload("res://render/canvas2d.gd")
const View := preload("res://render/view.gd")
const People := preload("res://render/paint/people.gd")
const Look := preload("res://render/look.gd")

const ZOOM := 4.0
const CELL := Vector2(260, 200)


func _initialize() -> void:
	var ids: Array = ["aqua", "wick", "oxa", "lume", "kohl", "rust", "vesper", "tallow", "corri", "aurum"]
	var poses := [
		{"name": "standing", "vx": 0.0, "vy": 0.0, "grounded": true, "atk": 0.0},
		{"name": "running", "vx": 288.0, "vy": 0.0, "grounded": true, "atk": 0.0, "x": 31.0},
		{"name": "rising", "vx": 120.0, "vy": -400.0, "grounded": false, "atk": 0.0},
		{"name": "swinging", "vx": 0.0, "vy": 0.0, "grounded": true, "atk": 0.45},
	]
	var size := Vector2i(int(CELL.x * poses.size()), int(CELL.y * ids.size()))
	var vp := SubViewport.new()
	vp.size = size
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	root.add_child(vp)
	var node := Node2D.new()
	vp.add_child(node)
	var c := Canvas2D.new(node)
	var sim := Sim.new()
	sim.setup_sandbox()
	sim.time = 3.2
	var v := View.new(c, sim)
	v.look = "painted"
	v.frame()
	c.begin_frame()
	c.fill_style = "#1d2a33"
	c.fill_rect(0, 0, size.x, size.y)
	for row in ids.size():
		var ch: Dictionary = sim.CHARS[ids[row]]
		for col in poses.size():
			var p: Dictionary = poses[col]
			var o := Vector2(col * CELL.x, row * CELL.y)
			c.fill_style = "#26353f" if (row + col) % 2 == 0 else "#22313a"
			c.fill_rect(o.x, o.y, CELL.x, CELL.y)
			c.save()
			c.translate(o.x + CELL.x / 2, o.y + CELL.y - 22)
			c.scale(ZOOM, ZOOM)
			var pose := {"x": p.get("x", 0.0), "vx": p.vx, "vy": p.vy, "grounded": p.grounded, "face": 1, "sq": 1.0,
				"atk": p.atk, "dash": false, "charge": false, "phase": 1.1}
			People.draw(v, 0, 0, Look.PEOPLE[ids[row]], pose, ch)
			c.restore()
		c.fill_style = "#cfe3f2"
		c.font = '600 16px "Chakra Petch", sans-serif'
		c.fill_text("%s  %s" % [ch.name, ch.sym], 10, row * CELL.y + 22)
	c.flush()
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	var out := ProjectSettings.globalize_path("res://").path_join("../build/cast.png")
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	img.save_png(out)
	print("wrote ", out)
	quit()
