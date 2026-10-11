extends "res://tests/lib/case.gd"
## Wider screens see more world to the sides, at the same height, up to 20:9.
## Decided at stage 1; see main.gd.

const MainScript := preload("res://main.gd")
const Sim := preload("res://core/sim/sim.gd")
const Dev := preload("res://dev/dev.gd")
const Canvas2D := preload("res://render/canvas2d.gd")
const View := preload("res://render/view.gd")
const Backdrop := preload("res://render/paint/backdrop.gd")
const Town := preload("res://render/paint/town.gd")
const Works := preload("res://render/paint/works.gd")
const Ground := preload("res://render/paint/ground.gd")
const Actors := preload("res://render/paint/actors.gd")


func test_the_view_for_real_screens() -> void:
	var cases := [
		["a 16:9 monitor", Vector2(1920, 1080), Vector2i(960, 540)],
		["a 16:10 MacBook", Vector2(2560, 1600), Vector2i(960, 540)],
		["an iPad, 4:3", Vector2(2048, 1536), Vector2i(960, 540)],
		["an iPhone, 19.5:9", Vector2(2532, 1170), Vector2i(1169, 540)],
		["a 20:9 Android", Vector2(2400, 1080), Vector2i(1200, 540)],
		["an ultrawide, capped at 20:9", Vector2(3440, 1440), Vector2i(1200, 540)],
	]
	for c in cases:
		eq(MainScript.view_size_for(c[1]), c[2], c[0])


func test_the_camera_centres_on_a_wide_view() -> void:
	for w in [960.0, 1169.0, 1200.0]:
		var dev := Dev.new()
		dev.sandbox()
		dev.sim.W = w
		dev.warp(8000, 202)
		dev.tick(240)
		var p = dev.sim.player
		var want := clampf(p.x + 11 - w / 2 + p.face * 40, 0, dev.sim.WORLD_W - w)
		near(dev.sim.cam, want, 0.5, "at %d wide the player sits where he does at 960" % w)
		# and at the world's east edge it stops, a full view's width from the end
		dev.warp(13700, 400)
		dev.tick(400)
		near(dev.sim.cam, dev.sim.WORLD_W - w, 0.5, "at %d wide the camera stops at the world's edge" % w)


func test_drawing_runs_at_every_width() -> void:
	var sim := Sim.new()
	sim.setup_sandbox()
	var node := Node2D.new()
	for w in [960.0, 1169.0, 1200.0]:
		sim.W = w
		for spot in [[180, 0], [8000, -100], [6400, -1300], [4400, 700], [13800 - w, 0]]:
			sim.cam = spot[0]
			sim.cam_y = spot[1]
			var c := Canvas2D.new(node)
			var v := View.new(c, sim)
			v.frame()
			c.save()
			Backdrop.draw_background(v)
			c.translate(0, -v.cam_y)
			Ground.draw_solids(v)
			Ground.draw_breakables(v)
			Ground.draw_hazards(v)
			Works.draw_works(v)
			Town.draw_town(v)
			Actors.draw_player(v)
			Actors.draw_parts(v)
			c.restore()
			Backdrop.draw_vignette(v)
		check(true, "painted everywhere at %d wide" % w)
	node.free()
