extends RefCounted
## What comes over the top of the world: the map (N) and the memory. Line-for-
## line ports of the prototype's drawMap and drawMemory. Screen space — the
## frame draws these after the world's restore, as step() does:
##   if (mapOpen) drawMap(); drawMemory(); drawVignette();

const View := preload("res://render/view.gd")
const Canvas2D := preload("res://render/canvas2d.gd")

## the map's survey total (the prototype's MAP_TOTAL; not among the extracted
## constants, so written here as the prototype has it)
const MAP_TOTAL := 620


static func draw_map(v: View) -> void:
	var c = v.c
	var time := v.time
	var W := v.W
	var H := v.H
	var sim = v.sim
	var player = sim.player
	var MAP_CELL: float = v.K.MAP_CELL
	var FLOOR_Y: float = v.K.FLOOR_Y
	var WORLD_W: float = v.K.WORLD_W
	var explored: Dictionary = sim.explored

	# The sheet frames what you KNOW, not the whole world — so early on your
	# corner of the cave fills the page, and it draws back as you walk.
	var cells: Array = []
	var X0 := 1e9
	var X1 := -1e9
	var Y0 := 1e9
	var Y1 := -1e9
	for k in explored:
		var i: int = k.find(",")
		var cc := int(k.substr(0, i))
		var r := int(k.substr(i + 1))
		cells.append([cc, r])
		X0 = minf(X0, cc * MAP_CELL)
		X1 = maxf(X1, (cc + 1) * MAP_CELL)
		Y0 = minf(Y0, r * MAP_CELL)
		Y1 = maxf(Y1, (r + 1) * MAP_CELL)
	if X0 > X1:
		X0 = 0
		X1 = 1200
		Y0 = 200
		Y1 = 700
	X0 -= MAP_CELL
	X1 += MAP_CELL
	Y0 -= MAP_CELL
	Y1 += MAP_CELL
	var sc := minf(minf((W - 90) / (X1 - X0), (H - 170) / (Y1 - Y0)), 0.34)
	var ox := (W - (X1 + X0) * sc) / 2
	var oy := (H + 40 - (Y1 + Y0) * sc) / 2
	var mx := func(wx: float) -> float: return ox + wx * sc
	var my := func(wy: float) -> float: return oy + wy * sc

	c.save()
	c.fill_style = "rgba(7,9,13,.985)"
	c.fill_rect(0, 0, W, H)

	c.font = "600 15px \"Chakra Petch\", sans-serif"
	c.fill_style = "#8fe7ff"
	c.text_align = "center"
	c.fill_text("WHERE YOU HAVE BEEN", W / 2, 44)
	c.font = "10px \"IBM Plex Mono\", monospace"
	c.fill_style = "rgba(190,220,235,.45)"
	c.fill_text("drawn by Fen, who walked all of it · N to put it away", W / 2, 62)

	# Everything is clipped to the cells you have been in. The prototype
	# clips to the union of every cell's rect at once; the canvas stand-in
	# clips to one shape, so each piece is cut against the cells it actually
	# touches instead — the same picture, built cell by cell.
	var cell_px: float = MAP_CELL * sc + 0.6
	var cell_rect := func(cc: int, r: int) -> Rect2:
		return Rect2(mx.call(cc * MAP_CELL), my.call(r * MAP_CELL), cell_px, cell_px)
	var clipped := func(rect: Rect2) -> void:
		# fill rect where it lies inside any explored cell. The rect is in
		# screen space; a cell's padded rect reaches .6px into its neighbours,
		# so one more cell up and left is looked at too.
		var c0 := int(floorf((rect.position.x - ox) / sc / MAP_CELL)) - 1
		var c1 := int(floorf((rect.end.x - ox) / sc / MAP_CELL))
		var r0 := int(floorf((rect.position.y - oy) / sc / MAP_CELL)) - 1
		var r1 := int(floorf((rect.end.y - oy) / sc / MAP_CELL))
		for cc in range(c0, c1 + 1):
			for r in range(r0, r1 + 1):
				if not explored.has("%d,%d" % [cc, r]):
					continue
				var part: Rect2 = rect.intersection(cell_rect.call(cc, r))
				if part.size.x > 0 and part.size.y > 0:
					c.fill_rect(part.position.x, part.position.y, part.size.x, part.size.y)

	# the ground you know about
	c.fill_style = "rgba(143,231,255,.05)"
	for cr in cells:
		var rc: Rect2 = cell_rect.call(cr[0], cr[1])
		c.fill_rect(rc.position.x, rc.position.y, rc.size.x, rc.size.y)
	for s2 in sim.all_solids():
		if s2.gate:
			continue
		c.fill_style = "#c98a3a" if s2.grate else ("#5f7f96" if s2.works else ("#6f9a5e" if s2.oneway else "#8a7a63"))
		clipped.call(Rect2(mx.call(s2.x), my.call(s2.y), maxf(1.2, s2.w * sc), maxf(1.2, s2.h * sc)))
	c.fill_style = "#b9d6df"
	for hz in sim.hazards:
		if not sim.erased(hz):
			clipped.call(Rect2(mx.call(hz.x), my.call(hz.y), maxf(1, hz.w * sc), 2))
	for n in sim.nodes:
		c.fill_style = "#ffcf7a" if n.lit else "rgba(255,207,122,.35)"
		var nx: float = mx.call(n.x)
		var ny: float = my.call(n.y) - 3
		# a node dot is only drawn where its cell has been walked; it's cut to
		# that cell when it sits on an edge of what you know
		var home := Vector2i(int(floorf(n.x / MAP_CELL)), int(floorf((n.y - 3 / sc) / MAP_CELL)))
		var whole := true
		for cc in range(int(floorf((n.x - 4 / sc) / MAP_CELL)), int(floorf((n.x + 4 / sc) / MAP_CELL)) + 1):
			for r in range(int(floorf((n.y - 7 / sc) / MAP_CELL)), int(floorf((n.y + 1 / sc) / MAP_CELL)) + 1):
				if not explored.has("%d,%d" % [cc, r]):
					whole = false
		if not whole and not explored.has("%d,%d" % [home.x, home.y]):
			continue
		c.save()
		if not whole:
			var hr: Rect2 = cell_rect.call(home.x, home.y)
			c.begin_path()
			c.rect(hr.position.x, hr.position.y, hr.size.x, hr.size.y)
			c.clip()
		c.begin_path()
		c.arc(nx, ny, 3.2, 0, 6.283)
		c.fill()
		c.restore()
	c.restore()

	# you, on top of the clip so you are never hidden
	var px: float = mx.call(player.x + 11)
	var py: float = my.call(player.y + 13)
	c.save()
	v.glow(px, py, 22, "#8fe7ff", 0.5)
	c.fill_style = "#eafdff"
	c.begin_path()
	c.arc(px, py, 3.6, 0, 6.283)
	c.fill()
	c.stroke_style = Canvas2D.rgba(143, 231, 255, 0.35 + 0.3 * sin(time * 4))
	c.line_width = 1.4
	c.begin_path()
	c.arc(px, py, 8 + 3 * sin(time * 4), 0, 6.283)
	c.stroke()
	c.restore()

	# names of the places you have been
	# names, but only where there is room for one — and stacked rather than
	# printed on top of each other where two areas sit side by side
	c.font = "9px \"Chakra Petch\", sans-serif"
	c.text_align = "center"
	var placed: Array = []
	var labels: Array = []
	for a in sim.AREAS:
		if a.get("name", "") != "" and minf(a.x1, WORLD_W) - a.x0 > 620:
			labels.append({"name": a.name, "ax": (a.x0 + minf(a.x1, WORLD_W)) / 2,
				"ay": FLOOR_Y - 40 if not a.has("y0") else (a.y0 + minf(a.y1, 1500)) / 2})
	labels.sort_custom(func(p, q): return p.ax < q.ax)
	for L in labels:
		if not explored.has("%d,%d" % [int(floorf(L.ax / MAP_CELL)), int(floorf(L.ay / MAP_CELL))]):
			continue
		var sx2: float = mx.call(L.ax)
		var sy2: float = my.call(L.ay) - 10
		var tries := 0
		while tries < 6 and placed.any(func(q): return absf(q.x - sx2) < L.name.length() * 3.4 + 16 and absf(q.y - sy2) < 11):
			sy2 -= 11
			tries += 1
		placed.append({"x": sx2, "y": sy2})
		c.fill_style = "rgba(190,220,235,.62)"
		c.fill_text(L.name, sx2, sy2)
	c.text_align = "left"
	c.font = "9px \"IBM Plex Mono\", monospace"
	c.fill_style = "rgba(190,220,235,.35)"
	var pct := mini(99, int(floorf(explored.size() / float(MAP_TOTAL) * 100 + 0.5)))
	c.fill_text("surveyed %d%%" % (100 if explored.size() >= MAP_TOTAL else pct), 40, H - 28)


static func draw_memory(v: View) -> void:
	var c = v.c
	var time := v.time
	var W := v.W
	var H := v.H
	var memory: Variant = v.sim.memory
	if memory == null:
		return
	var p := sin(memory.t * 3.4)
	c.save()
	# the room drains out
	c.global_composite_operation = "saturation"
	c.fill_style = "#808080"
	c.fill_rect(0, 0, W, H)
	c.global_composite_operation = "source-over"
	c.fill_style = Canvas2D.rgba(120, 14, 20, 0.24 + 0.12 * p)
	c.fill_rect(0, 0, W, H)

	# hard bars top and bottom
	c.fill_style = "#0a0406"
	c.fill_rect(0, 0, W, 44)
	c.fill_rect(0, H - 44, W, 44)
	# the alarm strip
	c.fill_style = Canvas2D.rgba(255, 60, 70, 0.28 + 0.3 * maxf(0, p))
	c.fill_rect(0, 44, W, 4)
	c.fill_rect(0, H - 48, W, 4)

	# her. You do not see her — you see the shape the light is missing.
	if memory.t > 1.6:
		var a := View.clamp((memory.t - 1.6) / 1.4, 0, 1)
		var cx := W * 0.68
		var base := H - 78
		var hh := 264 * a

		# everything behind her is lit
		c.save()
		c.global_composite_operation = "lighter"
		var g = c.create_radial_gradient(cx, base - hh * 0.66, 10, cx, base - hh * 0.66, 340)
		g.add_color_stop(0, Canvas2D.rgba(255, 238, 218, 0.42 * a))
		g.add_color_stop(0.55, Canvas2D.rgba(255, 214, 190, 0.14 * a))
		g.add_color_stop(1, "rgba(255,214,190,0)")
		c.fill_style = g
		c.fill_rect(cx - 360, base - 420, 720, 470)
		c.restore()

		# and she is the hole in it: head, shoulders, a long coat to the floor
		var hd := hh * 0.085
		var sh := hh * 0.175
		var wa := hh * 0.125
		var hem := hh * 0.215
		var neckY := base - hh * 0.845
		var shY := base - hh * 0.78
		var waY := base - hh * 0.40
		c.fill_style = "#06040a"
		c.begin_path()
		c.arc(cx, base - hh * 0.915, hd, 0, 6.283)
		c.fill()
		c.begin_path()
		c.move_to(cx - hd * 0.42, neckY)
		c.quadratic_curve_to(cx - sh * 0.8, shY - hh * 0.01, cx - sh, shY + hh * 0.04)    # left shoulder
		c.quadratic_curve_to(cx - sh * 0.92, waY - hh * 0.10, cx - wa, waY)              # arm down the side
		c.quadratic_curve_to(cx - hem * 0.9, base - hh * 0.16, cx - hem, base)           # hem
		c.quadratic_curve_to(cx, base + hh * 0.022, cx + hem, base)
		c.quadratic_curve_to(cx + hem * 0.9, base - hh * 0.16, cx + wa, waY)
		c.quadratic_curve_to(cx + sh * 0.92, waY - hh * 0.10, cx + sh, shY + hh * 0.04)
		c.quadratic_curve_to(cx + sh * 0.8, shY - hh * 0.01, cx + hd * 0.42, neckY)
		c.close_path()
		c.fill()

		# the edge of her, where the light gives up
		c.global_alpha = 0.45 + 0.3 * sin(time * 5)
		c.stroke_style = "#ffe4cc"
		c.line_width = 1.5
		c.stroke()
		c.begin_path()
		c.arc(cx, base - hh * 0.915, hd, 0, 6.283)
		c.stroke()
		c.global_alpha = 1

	# grain
	c.global_alpha = 0.1
	var gr := v.seeded(int(floorf(memory.t * 20)))
	c.fill_style = "#ffffff"
	for i in 40:
		var gx := gr.next() * W
		var gy := 44 + gr.next() * (H - 88)
		var gw := 2 + gr.next() * 40
		c.fill_rect(gx, gy, gw, 1)
	c.restore()
