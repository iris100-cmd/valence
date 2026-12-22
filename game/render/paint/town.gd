extends RefCounted
## Firstlight: round huts with lit windows, lanterns on posts.
## A line-for-line port of the prototype's drawTown(). The townsfolk are
## drawn by drawNpcs, which is stage 4.
##
## A world-layer function: it runs inside translate(0, -camY), so it
## subtracts `cam` from x and never subtracts camY.

const Scenery := preload("res://render/paint/scenery.gd")


static func draw_town(v) -> void:
	var c = v.c
	var cam: float = v.cam
	var time: float = v.time
	var W: float = v.W
	var houses: Array = v.sc.houses
	var TOWN_X0: float = v.K.TOWN_X0
	var TOWN_X1: float = v.K.TOWN_X1
	var TOWN_Y: float = v.K.TOWN_Y

	if cam > TOWN_X1 + 200 or cam + W < TOWN_X0 - 200:
		return
	# the painted look builds its huts in detail (Scenery) - not the prototype's
	if v.look == "painted":
		Scenery.draw_town(v)
		return
	for hh in houses:
		var sx: float = hh.x - cam
		if sx < -260 or sx > W + 260:
			continue
		var base := TOWN_Y
		var top: float = base - hh.h
		var wall := "#6d5138" if hh.tone != 0 else "#5c4430"
		var roof := "#8a6a42" if hh.tone != 0 else "#74563a"

		# body
		c.fill_style = wall
		c.begin_path()
		c.move_to(sx, base)
		c.line_to(sx, top + 16)
		c.quadratic_curve_to(sx, top, sx + 16, top)
		c.line_to(sx + hh.w - 16, top)
		c.quadratic_curve_to(sx + hh.w, top, sx + hh.w, top + 16)
		c.line_to(sx + hh.w, base)
		c.close_path()
		c.fill()

		# domed roof
		c.fill_style = roof
		c.begin_path()
		c.move_to(sx - 12, top + 6)
		c.quadratic_curve_to(sx + hh.w / 2, top - hh.h * 0.42, sx + hh.w + 12, top + 6)
		c.quadratic_curve_to(sx + hh.w / 2, top - 4, sx - 12, top + 6)
		c.close_path()
		c.fill()

		# windows, warm
		var glow2: float = 0.72 + 0.28 * sin(time * 1.3 + hh.ph)
		for i in int(hh.win):
			var wx: float = sx + hh.w * (i + 1) / (hh.win + 1) - 11
			var wy: float = top + 30
			c.save()
			c.global_alpha = glow2
			v.glow(wx + 11, wy + 13, 34, "#ffcf7a", 0.32)
			c.fill_style = "#ffd88f"
			c.begin_path()
			c.move_to(wx, wy + 22)
			c.line_to(wx, wy + 7)
			c.quadratic_curve_to(wx, wy - 4, wx + 11, wy - 4)
			c.quadratic_curve_to(wx + 22, wy - 4, wx + 22, wy + 7)
			c.line_to(wx + 22, wy + 22)
			c.close_path()
			c.fill()
			c.restore()

		# door
		c.fill_style = "#3a2716"
		c.begin_path()
		c.move_to(sx + hh.w / 2 - 15, base)
		c.line_to(sx + hh.w / 2 - 15, base - 26)
		c.quadratic_curve_to(sx + hh.w / 2, base - 46, sx + hh.w / 2 + 15, base - 26)
		c.line_to(sx + hh.w / 2 + 15, base)
		c.close_path()
		c.fill()

		if hh.lantern:
			var lx: float = sx + hh.w + 22
			var ly: float = base - 62
			c.stroke_style = "#4a331e"
			c.line_width = 3
			c.begin_path()
			c.move_to(lx, base)
			c.line_to(lx, ly)
			c.stroke()
			c.begin_path()
			c.move_to(lx, ly)
			c.line_to(lx + 13, ly)
			c.stroke()
			var bob: float = sin(time * 1.1 + hh.ph) * 2
			v.glow(lx + 13, ly + 12 + bob, 44, "#ffcf7a", 0.34 + 0.1 * sin(time * 2 + hh.ph))
			c.fill_style = "#ffd88f"
			c.begin_path()
			c.ellipse(lx + 13, ly + 12 + bob, 6, 8, 0, 0, 6.283)
			c.fill()
