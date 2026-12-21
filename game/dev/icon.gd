extends SceneTree
## Draws the app icon: Aqua, by the game's own drawPlayer, large, on the
## interface's dark blue - a placeholder in the code-drawn look, like the rest
## of the art, until there's an art direction.
##
##   godot --path game -s res://dev/icon.gd --quit-after 600
##
## (with a window: the headless renderer draws nothing). Writes res://icon.png,
## 1024 square, and the plain background Android's adaptive icons want under
## it. Phones cut launcher icons to a circle or a rounded square, keeping
## about the middle two thirds, so the atom sits inside that.

const Sim := preload("res://core/sim/sim.gd")
const Canvas2D := preload("res://render/canvas2d.gd")
const View := preload("res://render/view.gd")
const Actors := preload("res://render/paint/actors.gd")

const SIZE := 1024


func _initialize() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(SIZE, SIZE)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	root.add_child(vp)
	var node := Node2D.new()
	vp.add_child(node)
	var c := Canvas2D.new(node)
	var sim := Sim.new()
	sim.setup_sandbox()
	sim.set_party(["aqua"])
	sim.active = 0
	sim.sync_active()
	var p = sim.player
	# drawPlayer puts the atom at (x + 11 - cam, y + 13): at the origin
	p.x = -11.0
	p.y = -13.0
	p.face = 1
	p.phase = 1.1          # the electron out in front, on the right
	p.sq = 1.0
	p.trail = []
	p.iframe = 0.0
	p.swap_fx = 0.0
	p.charge = 0.0
	p.dash = null
	p.flare = null
	p.dead = 0.0
	sim.cam = 0.0
	sim.cam_y = 0.0
	sim.time = 3.2
	var v := View.new(c, sim)
	v.frame()
	c.begin_frame()
	c.fill_style = "#08101a"
	c.fill_rect(0, 0, SIZE, SIZE)
	c.translate(SIZE / 2.0, SIZE / 2.0)
	# the outer shell is 24 across from the centre: make it 30% of the icon
	var k := SIZE * 0.3 / 24.0
	c.scale(k, k)
	Actors.draw_player(v)
	c.flush()
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.save_png("res://icon.png")
	# Android's adaptive icons have a background layer too: the same blue
	var bg := Image.create_empty(432, 432, false, Image.FORMAT_RGB8)
	bg.fill(Color("#08101a"))
	bg.save_png("res://icon_background.png")
	print("wrote res://icon.png and res://icon_background.png")
	quit()
