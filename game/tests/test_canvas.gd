extends "res://tests/lib/case.gd"
## The canvas stand-in and the decoration noise: the pieces every drawing
## function stands on, checked against what the browser does.

const Canvas2D := preload("res://render/canvas2d.gd")
const Gradient2D := preload("res://render/gradient2d.gd")
const Seeded := preload("res://core/seeded.gd")


func test_colours_parse_like_the_browser() -> void:
	eq(Canvas2D.color("#418f2b"), Color8(0x41, 0x8f, 0x2b), "#rrggbb")
	var c := Canvas2D.color("rgba(190,235,255,0.24)")
	near(c.r, 190 / 255.0, 1e-6, "rgba red")
	near(c.a, 0.24, 1e-6, "rgba alpha")
	near(Canvas2D.color("rgba(180,92,255,.18)").a, 0.18, 1e-6, "a leading-dot alpha")
	near(Canvas2D.color("rgb(10,20,30)").a, 1.0, 1e-6, "rgb() is opaque")


## the first three states of seeded() for four seeds, from the prototype's
## own function run in node — including a negative seed and the largest
## unsigned one, which is where a port of `>>> 0` goes wrong. Compared as the
## exact integers behind each value: a 17-digit decimal literal doesn't
## always read back as the same double.
func test_seeded_is_the_prototypes_bit_for_bit() -> void:
	var want := {
		76: [1140408123, 738962270, 3682343717],
		191: [1331828498, 2589805385, 2571885588],
		-60: [914032723, 3592057238, 3165551613],
		4294967295: [1012239698, 806866057, 579071060],
	}
	for seed in want:
		var r := Seeded.new(seed)
		for i in 3:
			var v := r.next()
			eq(int(v * 4294967296.0), want[seed][i], "seeded(%d) value %d" % [seed, i + 1])
			eq(v, want[seed][i] / 4294967296.0, "seeded(%d) value %d as the value" % [seed, i + 1])


## the canvas sweeps clockwise from start to end unless told otherwise, and
## 0..6.283 is not quite a full turn
func test_arcs_sweep_like_the_canvas() -> void:
	near(Canvas2D._sweep(0, 6.283, false), 6.283, 1e-9, "0 → 6.283 clockwise")
	near(Canvas2D._sweep(PI, 0, false), PI, 1e-9, "π → 0 clockwise goes the long way round")
	near(Canvas2D._sweep(0, PI / 2, true), -1.5 * PI, 1e-9, "0 → π/2 anticlockwise")
	near(Canvas2D._sweep(0, 7.0, false), TAU, 1e-9, "more than a turn is a full circle")


func test_transforms_compose_like_the_canvas() -> void:
	var node := Node2D.new()
	var c := Canvas2D.new(node)
	c.translate(100, 50)
	c.scale(2, 3)
	c.begin_path()
	c.move_to(1, 1)
	eq(c._subpaths[0].pts[0], Vector2(102, 53), "translate then scale: (1,1) → (102,53)")
	c.save()
	c.rotate(PI / 2)
	c.move_to(1, 0)
	var p: Vector2 = c._subpaths[1].pts[0]
	near(p.x, 100.0, 1e-9, "rotation applies inside the earlier scale (x)")
	near(p.y, 53.0, 1e-9, "rotation applies inside the earlier scale (y)")
	c.restore()
	c.move_to(1, 0)
	eq(c._subpaths[2].pts[0], Vector2(102, 50), "restore brings the old transform back")
	node.free()


func test_gradients_place_points_like_the_canvas() -> void:
	var lin := Gradient2D.linear(0, 0, 100, 0)
	near(lin.t_at(Vector2(25, 40)), 0.25, 1e-9, "linear: a quarter of the way along")
	near(lin.t_at(Vector2(-50, 0)), -0.5, 1e-9, "linear: before the start (padded when sampled)")
	var rad := Gradient2D.radial(0, 0, 10, 0, 0, 30)
	near(rad.t_at(Vector2(20, 0)), 0.5, 1e-9, "radial with an inner radius: halfway between the circles")
	# the atom highlight: a 1px circle up and left inside a 13px one
	var atom := Gradient2D.radial(-3.12, -3.9, 1, 0, 0, 13)
	near(atom.t_at(Vector2(-3.12, -3.9)), 0.0, 0.08, "two-circle: the inner centre is (about) the start")
	near(atom.t_at(Vector2(13, 0)), 1.0, 1e-6, "two-circle: the outer rim is the end")
	atom.add_color_stop(0, "#ffffff")
	atom.add_color_stop(1, "#000000")
	var mid: Color = atom.color_at(Vector2(0, 0))
	check(mid.r > 0.0 and mid.r < 1.0, "two-circle: between the two is in between (%s)" % mid)
	var g := Gradient2D.linear(0, 0, 10, 0)
	g.add_color_stop(0, "#000000")
	g.add_color_stop(1, "rgba(0,0,0,0)")
	near(g.sample(0.5).a, 0.5, 1e-6, "stops interpolate")


## every call the drawing code makes runs without a script error
func test_every_call_draws() -> void:
	var node := Node2D.new()
	var c := Canvas2D.new(node)
	c.save()
	c.fill_style = "#418f2b"
	c.fill_rect(0, 0, 10, 10)
	c.global_alpha = 0.5
	c.begin_path()
	c.move_to(0, 0)
	c.quadratic_curve_to(10, -10, 20, 0)
	c.line_to(20, 10)
	c.close_path()
	c.fill()
	c.begin_path()
	c.rect(0, 0, 50, 50)
	c.clip()
	c.stroke_style = "rgba(255,255,255,.85)"
	c.line_width = 2.4
	c.line_cap = "round"
	c.begin_path()
	c.move_to(-10, 5)
	c.line_to(60, 5)
	c.stroke()
	var gr := c.create_radial_gradient(5, 5, 1, 8, 8, 13)
	gr.add_color_stop(0, "#ffffff")
	gr.add_color_stop(1, "#5fbede")
	c.fill_style = gr
	c.begin_path()
	c.arc(8, 8, 13, 0, 6.283)
	c.fill()
	c.shadow_color = "#4fd6e0"
	c.shadow_blur = 9
	c.fill_style = "#ffffff"
	c.begin_path()
	c.ellipse(3, 3, 3.2, 2, 0.3, 0, 6.283)
	c.fill()
	c.restore()
	c.stroke_rect(0, 0, 5, 5)
	check(c._stack.is_empty(), "save and restore balance")
	node.free()


## a blend change moves drawing onto a child item that blends that way, and
## back to normal moves on again rather than under it; save/restore covers the
## blend; the children are reused frame to frame, not piled up
func test_blends_layer_in_order_and_are_reused() -> void:
	var node := Node2D.new()
	var c := Canvas2D.new(node)
	for frame in 3:
		c.begin_frame()
		check(c._rid == c._base, "frame %d starts on the node's own item" % frame)
		c.fill_rect(0, 0, 10, 10)
		c.global_composite_operation = "saturation"
		var sat := c._rid
		check(sat != c._base, "saturation draws on a child")
		c.fill_rect(0, 0, 10, 10)
		c.save()
		c.global_composite_operation = "lighter"
		check(c._rid != sat, "lighter on another")
		c.restore()
		eq(c.global_composite_operation, "saturation", "restore brings the blend back")
		check(c._rid != sat and c._rid != c._base, "and goes on to a fresh item, above both")
		c.global_composite_operation = "saturation"
		c.global_composite_operation = "saturation"
		eq(c._layer_i, 3, "setting the same blend twice doesn't start a layer")
	eq(c._layers.size(), 3, "three frames, the same three child items")
	node.free()


## setLineDash: on and off along the line, the pattern running on round
## corners, an odd list used twice over, [] back to solid
func test_dashes_fall_where_the_canvas_puts_them() -> void:
	var node := Node2D.new()
	var c := Canvas2D.new(node)
	c.stroke_style = "#ffffff"
	c.line_width = 1
	c.set_line_dash([5, 4])
	c.trace = []
	c.begin_path()
	c.move_to(0, 0)
	c.line_to(100, 0)
	c.stroke()
	var xs: Array = c.trace.map(func(t): return [t[1].position.x, t[1].end.x])
	eq(xs.size(), 12, "a 100px line in 5-on 4-off is twelve dashes")
	eq(xs[0], [0.0, 5.0], "the first starts where the line does")
	eq(xs[1], [9.0, 14.0], "the next after the gap")
	eq(xs[-1], [99.0, 100.0], "and the last is the line's last pixel")
	# round a corner: a 10 x 10 square's edges are 40px of pattern in one go
	c.trace = []
	c.stroke_rect(0, 0, 10, 10)
	eq(c.trace[0][1], Rect2(0, 0, 5, 0), "the first dash along the top")
	eq(c.trace[1][1], Rect2(9, 0, 1, 4), "the next turns the corner: 1px along, the other 4 down the side")
	c.trace = []
	c.set_line_dash([3])
	c.begin_path()
	c.move_to(0, 0)
	c.line_to(12, 0)
	c.stroke()
	eq(c.trace.map(func(t): return [t[1].position.x, t[1].end.x]), [[0.0, 3.0], [6.0, 9.0]], "[3] is 3 on, 3 off")
	c.set_line_dash([])
	c.trace = []
	c.begin_path()
	c.move_to(0, 0)
	c.line_to(12, 0)
	c.stroke()
	eq(c.trace.size(), 1, "and [] is a solid line again")
	node.free()
