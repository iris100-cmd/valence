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


## Plain fills one after another go to the renderer as one triangle array
## (each used to be its own, 700 to 850 a frame); anything else drawn between
## them sends what's waiting first, so the order holds; a frame's end sends
## the rest.
func test_fills_go_out_together() -> void:
	var node := Node2D.new()
	var c := Canvas2D.new(node)
	c.begin_frame()
	for i in 100:
		c.fill_style = "#418f2b" if i % 2 else "rgba(255,255,255,.5)"
		c.fill_rect(i, 0, 1, 1)
	eq(c.commands, 0, "nothing sent while the fills keep coming")
	c.flush()
	eq(c.commands, 1, "a hundred fills, two colours: one command")
	c.begin_frame()
	c.fill_rect(0, 0, 1, 1)
	c.stroke_style = "#ffffff"
	c.begin_path()
	c.move_to(0, 0)
	c.line_to(5, 7)
	c.stroke()
	eq(c.commands, 2, "a stroke sends the fill waiting before it, then itself")
	c.fill_rect(2, 2, 1, 1)
	c.flush()
	eq(c.commands, 3, "and the fill after it goes after it")
	c.flush()
	eq(c.commands, 3, "nothing waiting, nothing sent")
	node.free()


## an atom's highlight (circles that don't share a centre) is drawn by the
## shader, on an item of its own; what's drawn next goes on a fresh item above
## it; a gradient with one centre stays where it is; and in a kept drawing,
## which is one item, the highlight is worked out on the CPU
func test_two_circle_gradients_draw_on_their_own_item() -> void:
	var node := Node2D.new()
	var c := Canvas2D.new(node)
	var highlight := func():
		var g := c.create_radial_gradient(5, 5, 1, 8, 8, 13)
		g.add_color_stop(0, "#ffffff")
		g.add_color_stop(1, "#5fbede")
		c.fill_style = g
		c.begin_path()
		c.arc(8, 8, 13, 0, 6.283)
		c.fill()
	c.begin_frame()
	c.fill_rect(0, 0, 4, 4)
	highlight.call()
	var on_shader := c._rid
	check(on_shader != c._base and c._on == "two-circle", "the highlight goes on an item of its own")
	highlight.call()
	eq(c._rid, on_shader, "and the next highlight on the same one")
	c.fill_style = "#ffffff"
	c.fill_rect(0, 0, 4, 4)
	check(c._rid != on_shader and c._rid != c._base and c._on == "plain", "a fill after it goes on a fresh item above it")
	var plain := c._rid
	var glow := c.create_radial_gradient(8, 8, 0, 8, 8, 30)
	glow.add_color_stop(0, "#ffffff")
	glow.add_color_stop(1, "rgba(0,0,0,0)")
	c.fill_style = glow
	c.fill_rect(0, 0, 16, 16)
	eq(c._rid, plain, "a glow (one centre) stays where it is")
	var r := RenderingServer.canvas_item_create()
	c.record(r, highlight)
	eq(c._rid, plain, "in a kept drawing, the highlight stays in the drawing")
	RenderingServer.free_rid(r)
	Canvas2D.shading = false
	c.begin_frame()
	highlight.call()
	eq(c._rid, c._base, "and with the shader off, it's the CPU's, where it is")
	Canvas2D.shading = true
	node.free()


## The shader's frame: each corner of the shape carries its point in a frame
## where the first circle's centre is 0 and the second's is (1, 0), and the
## radii in that frame's units. Worked through the shader's own formula
## (TWO_CIRCLE's fragment(), here line for line), every point must land where
## the canvas spec's formula on the CPU (t_at) puts it.
func test_the_shaders_frame_agrees_with_the_canvas() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var worst := 0.0
	var gradients := [
		Gradient2D.radial(-3.12, -3.9, 1, 0, 0, 13),             # every atom's highlight
		Gradient2D.radial(100, 50, 2, 140, 20, 60),              # moved, and the other way about
		Gradient2D.radial(0, 0, 30, 10, 0, 5),                   # shrinking
		Gradient2D.radial(0, 0, 5, 50, 0, 5),                    # a cone: the two radii the same
	]
	var nans := 0
	for g in gradients:
		var f: Array = g.two_circle_frame()
		for i in 400:
			var p := Vector2(rng.randf_range(-80, 200), rng.randf_range(-80, 120))
			var want: float = g.t_at(p)
			var got := _shader_w(f[0] * p, f[1], f[2])
			if is_nan(want) or is_nan(got):
				nans += 1
				check(is_nan(want) and is_nan(got), "both paint nothing at %s" % p)
				continue
			worst = maxf(worst, absf(got - want))
	# (to within Godot's 32-bit vectors: a ten-thousandth of the way across a
	# gradient is a thirtieth of one shade of 255)
	near(worst, 0.0, 1e-4, "the shader's frame puts every point where the canvas does")
	check(nans > 0, "and the points that paint nothing were tried too (%d)" % nans)


## TWO_CIRCLE's fragment(), line for line: w for a point in the frame, NAN for nothing
static func _shader_w(p: Vector2, r0: float, dr: float) -> float:
	var a := 1.0 - dr * dr
	var b := p.x + r0 * dr
	var c := p.dot(p) - r0 * r0
	var w := 0.0
	var paint := true
	if absf(a) < 1e-9:
		paint = absf(b) > 1e-12
		w = c / (2.0 * b) if paint else 0.0
	else:
		var disc := b * b - a * c
		paint = disc >= 0.0
		var s := sqrt(maxf(disc, 0.0))
		var wa := (b + s) / a
		var wb := (b - s) / a
		w = maxf(wa, wb)
		if r0 + w * dr < 0.0:
			w = minf(wa, wb)
	paint = paint and r0 + w * dr >= 0.0
	return w if paint else NAN


## Kept drawing: drawn once, then only put back in the order - moved, and
## hidden on a frame nobody asks for it; what's drawn after it goes above it;
## what can't be moved off the pixel grid it was drawn on (text) isn't kept;
## and what nobody has asked for in ten seconds is let go
func test_kept_drawing_is_drawn_once_and_put_back() -> void:
	var node := Node2D.new()
	var c := Canvas2D.new(node)
	var times := [0]
	var square := func():
		times[0] += 1
		c.fill_style = "#418f2b"
		c.fill_rect(0, 0, 10, 10)
	c.begin_frame()
	check(c.keep("square", square, Transform2D.IDENTITY), "kept")
	eq(c.drawn, 0, "and nothing drawn into the frame")
	var rid: RID = c._kept["square"].rid
	c.fill_rect(20, 0, 10, 10)
	check(c._rid != c._base, "what's drawn after it goes on an item above it")
	for i in 3:
		c.begin_frame()
		check(c.keep("square", square, Transform2D(0.0, Vector2(i * 5.0, 0))), "put back, frame %d" % i)
	eq(times[0], 1, "drawn once, however often it's put back")
	check(c._placed.has(rid), "in the order this frame")
	c.begin_frame()
	check(not c._placed.has(rid), "and out of it (hidden) on a frame nobody asked")
	var words := func(): c.fill_text("hi", 0, 10)
	check(not c.keep("words", words, Transform2D.IDENTITY), "text isn't kept: it's placed on the pixel grid")
	var line := func(): c.stroke_rect(0.5, 0.5, 10, 10)
	check(not c.keep("line", line, Transform2D.IDENTITY), "nor is a line drawn as exact pixel coverage")
	c.trace = []
	check(not c.keep("square", square, Transform2D.IDENTITY), "nor anything while a test is tracing the frame")
	c.trace = null
	for i in 540:
		c.begin_frame()
	check(c._kept.has("square"), "kept through nine seconds unasked for")
	for i in 120:
		c.begin_frame()
	check(not c._kept.has("square"), "and let go by eleven")
	node.free()
