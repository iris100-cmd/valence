extends RefCounted
## The story's own drawing: the people (NPCs) and the lesson hold's membrane.
## Line-for-line ports of the prototype's drawNpcs and drawHold. World layer —
## these run inside translate(0, -camY), so they subtract cam and never camY.

const View := preload("res://render/view.gd")


## Atoms that are not enemies: shells coming loose if they are decaying, tired
## eyes, a speech mark over anyone with something to say, and E when you're
## close enough to press it.
static func draw_npcs(v: View) -> void:
	var c = v.c
	var cam := v.cam
	var W := v.W
	var time := v.time
	for n in v.sim.npcs:
		var sx: float = n.x - cam
		if sx < -80 or sx > W + 80:
			continue
		var flick: float = (0.55 + 0.45 * sin(n.ph * 9 + sin(n.ph * 23))) if n.decay > 0 else 1.0
		var fade: float = View.clamp(n.gone / 1.6, 0, 1) if n.get("dead", false) else 1.0
		var bob: float = 0.0 if n.decay > 0 else sin(n.ph * 1.5) * 2.2
		c.save()
		c.global_alpha = fade
		var ny: float = n.y + bob
		var r: float = n.r
		v.glow(sx, ny, r * 3, n.get("color", "#e5b8ff"), 0.22 * flick)
		# shells, coming loose
		c.stroke_style = "rgba(190,235,255,%s)" % (0.2 * flick)
		c.line_width = 1
		for s2 in 2:
			var wob: float = n.decay * sin(n.ph * 5 + s2) * 6
			c.begin_path()
			c.ellipse(sx, ny, r + 13 + s2 * 10 + wob, r * 0.45 + 5 + s2 * 5, 0.3, 0, 6.283)
			c.stroke()
		c.global_alpha = fade * (flick if n.decay > 0 else 1.0)
		c.fill_style = n.get("rim", "#6b4a8a")
		c.begin_path()
		c.arc(sx, ny, r, 0, 6.283)
		c.fill()
		c.fill_style = n.get("color", "#e5b8ff")
		c.begin_path()
		c.arc(sx - r * 0.14, ny - r * 0.14, r * 0.82, 0, 6.283)
		c.fill()
		# tired eyes
		c.fill_style = "#20122c"
		c.begin_path()
		c.ellipse(sx - 5, ny - 2, 2.6, 1.1 if n.decay > 0 else 2.4, 0, 0, 6.283)
		c.fill()
		c.begin_path()
		c.ellipse(sx + 5, ny - 2, 2.6, 1.1 if n.decay > 0 else 2.4, 0, 0, 6.283)
		c.fill()
		if n.has("talk") and not n.get("talked", false):
			var hy: float = ny - r - 26 + sin(time * 2.4 + n.ph) * 3
			c.global_alpha = fade
			c.fill_style = "#ffd88f"
			c.begin_path()
			c.move_to(sx - 9, hy - 7)
			c.quadratic_curve_to(sx - 12, hy - 7, sx - 12, hy - 2)
			c.line_to(sx - 12, hy + 4)
			c.quadratic_curve_to(sx - 12, hy + 9, sx - 7, hy + 9)
			c.line_to(sx - 3, hy + 14)
			c.line_to(sx - 1, hy + 9)
			c.line_to(sx + 9, hy + 9)
			c.quadratic_curve_to(sx + 12, hy + 9, sx + 12, hy + 4)
			c.line_to(sx + 12, hy - 2)
			c.quadratic_curve_to(sx + 12, hy - 7, sx + 9, hy - 7)
			c.close_path()
			c.fill()
			c.fill_style = "#4a331e"
			for d in range(-1, 2):
				c.begin_path()
				c.arc(sx + d * 5, hy + 1, 1.5, 0, 6.283)
				c.fill()
			if n.get("near", false):
				c.text_align = "center"
				c.font = "700 11px \"Chakra Petch\", sans-serif"
				c.fill_style = "#eafdff"
				c.fill_text("E", sx, ny - r - 34)
				c.text_align = "left"
		if n.has("sym"):
			c.global_alpha = fade * 0.5
			c.text_align = "center"
			c.font = "600 9px \"Chakra Petch\", sans-serif"
			c.fill_style = n.get("color", "#e5b8ff")
			c.fill_text(n.sym, sx, ny - r - 12)
			c.text_align = "left"
		c.restore()


## The membrane across the road while a lesson holds you: only visible when
## you are close to it, brightest when you push on it.
static func draw_hold(v: View) -> void:
	var hold: Variant = v.sim.hold
	if hold == null:
		return
	var c = v.c
	var cam := v.cam
	var W := v.W
	var time := v.time
	var p = v.sim.player
	for edge in [[hold.x0, -1], [hold.x1, 1]]:
		var wx: float = edge[0]
		var side: int = edge[1]
		if side < 0 and not hold.armed:
			continue
		var sx: float = wx - cam
		if sx < -30 or sx > W + 30:
			continue
		var d: float = absf(p.x + p.w / 2 - wx)
		var a: float = View.clamp(1 - (d - 40) / 190, 0, 1) * 0.5
		if hold.side == side:
			a = minf(1, a + hold.bump * 0.75)
		if a <= 0.01:
			continue
		c.save()
		c.global_alpha = a
		var base: float = (hold.baseY if hold.baseY != null else v.sim.FLOOR_Y) + 4
		var hgt := 236.0
		var top: float = base - hgt
		var g = c.create_linear_gradient(sx - 12 * side, 0, sx + 4 * side, 0)
		g.add_color_stop(0, "rgba(143,243,255,0)")
		g.add_color_stop(1, "rgba(143,243,255,.30)")
		c.fill_style = g
		c.fill_rect(minf(sx, sx - 12 * side), top, 12, hgt)
		c.fill_style = "#8ff3ff"
		c.global_alpha = a * (0.5 + 0.3 * sin(time * 4.5))
		c.fill_rect(sx - 1, top, 2, hgt)
		var y: float = top
		while y < top + hgt:
			c.global_alpha = a * (0.2 + 0.28 * sin(time * 5 + y * 0.09 + side))
			c.fill_rect(sx - 3 * side, y, 6, 3)
			y += 26
		c.restore()
