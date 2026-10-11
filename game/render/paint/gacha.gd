extends RefCounted
## The pull animation: a bare proton, then exactly as many electrons as the
## atomic number spiralling into that element's real shells, a flash, and the
## card. Line-for-line port of the prototype's drawGacha. Screen layer — it
## runs after the world's transform is restored, over everything.

const View := preload("res://render/view.gd")


static func draw_gacha(v: View) -> void:
	var g: Variant = v.sim.gacha
	if g == null:
		return
	var c = v.c
	var W := v.W
	var H := v.H
	var time := v.time
	var p: Dictionary = g.p
	var R: Dictionary = v.sim.RARITY[p.rarity]
	c.save()
	c.fill_style = "rgba(3,6,12,.965)"
	c.fill_rect(0, 0, W, H)
	c.text_align = "center"
	c.font = "600 11px \"Chakra Petch\", sans-serif"
	c.fill_style = "#6f8399"
	c.fill_text("S U M M O N", W / 2, 52)

	var cx := W / 2
	var cy := H / 2

	if g.phase == "spiral":
		for s in 3:
			var rr := 40.0 + s * 34
			c.stroke_style = "rgba(79,214,224,%s)" % (0.12 - s * 0.03)
			c.line_width = 1
			c.begin_path()
			c.ellipse(cx, cy, rr, rr * 0.62, 0, 0, 6.283)
			c.stroke()
		var pulse: float = 1 + 0.09 * sin(g.t * 9)
		v.glow(cx, cy, 78 * pulse, "#ff7a59", 0.5)
		var pg = c.create_radial_gradient(cx - 4, cy - 5, 1, cx, cy, 19 * pulse)
		pg.add_color_stop(0, "#fff2ea")
		pg.add_color_stop(0.5, "#ff9a72")
		pg.add_color_stop(1, "#c73e1d")
		c.fill_style = pg
		c.begin_path()
		c.arc(cx, cy, 19 * pulse, 0, 6.283)
		c.fill()
		c.fill_style = "#3a0f06"
		c.font = "700 15px \"Chakra Petch\", sans-serif"
		c.fill_text("+", cx, cy + 5)

		for e in g.es:
			var k := View.clamp((g.t - e.delay) / 1.0, 0, 1)
			if k <= 0:
				continue
			var ease := 1 - pow(1 - k, 3)
			var rr: float = View.lerp(e.r0, 40 + e.shell * 34, ease)
			var a: float = e.a0 + ease * e.spin * 6.283 + (g.t * 1.4 if k >= 1 else 0.0)
			var ex: float = cx + cos(a) * rr
			var ey: float = cy + sin(a) * rr * 0.62
			c.save()
			c.fill_style = "#8ffcff"
			c.shadow_color = "#4fd6e0"
			c.shadow_blur = 12
			c.begin_path()
			c.arc(ex, ey, 3.4, 0, 6.283)
			c.fill()
			c.restore()
		c.fill_style = "#4fd6e0"
		c.font = "400 11px \"IBM Plex Mono\", monospace"
		var seen := int(floorf(float(g.settled) / maxi(1, g.shown) * p.num + 0.5))
		c.fill_text("%d / %d  e⁻  CAPTURED" % [seen, p.num], cx, H - 54)

	if g.phase == "reveal":
		var rise := minf(1, g.t / 0.4)
		var ease := 1 - pow(1 - rise, 3)
		v.glow(cx, cy - 6, 230, R.color, (0.42 if p.rarity == "legendary" else 0.26) * ease)
		if p.rarity == "legendary" or p.rarity == "epic":
			c.save()
			c.global_alpha = 0.5 * ease
			for i in 12:
				var a: float = i / 12.0 * 6.283 + time * 0.4
				c.stroke_style = R.color
				c.line_width = 1
				c.begin_path()
				c.move_to(cx + cos(a) * 120, cy + sin(a) * 120)
				var far: float = 240 + 26 * sin(time * 3 + i)
				c.line_to(cx + cos(a) * far, cy + sin(a) * far)
				c.stroke()
			c.restore()
		var tw := 168.0
		var th := 200.0
		var tx := cx - tw / 2
		var ty := cy - th / 2 - 18 + (1 - ease) * 26
		c.global_alpha = ease
		c.fill_style = "rgba(8,16,26,.92)"
		c.fill_rect(tx, ty, tw, th)
		c.stroke_style = R.color
		c.line_width = 2.2 if p.rarity == "legendary" else 1.4
		c.stroke_rect(tx + 0.5, ty + 0.5, tw - 1, th - 1)
		c.text_align = "left"
		c.fill_style = R.color
		c.font = "400 13px \"IBM Plex Mono\", monospace"
		c.fill_text(str(p.num), tx + 12, ty + 26)
		c.text_align = "center"
		c.save()
		c.shadow_color = R.color
		c.shadow_blur = 28
		c.fill_style = "#eafdff"
		c.font = "700 %dpx \"Chakra Petch\", sans-serif" % (62 if p.sym.length() > 1 else 84)
		c.fill_text(p.sym, cx, ty + 118)
		c.restore()
		c.fill_style = p.color
		c.font = "600 13px \"Chakra Petch\", sans-serif"
		c.fill_text(p.el.name, cx, ty + 152)
		c.fill_style = "#6f8399"
		c.font = "400 11px \"IBM Plex Mono\", monospace"
		c.fill_text(p.mass, cx, ty + 172)
		c.global_alpha = 1

		# rarity chip
		c.fill_style = R.color
		c.font = "700 11px \"Chakra Petch\", sans-serif"
		var spaced: Array = []
		for ch in String(R.label):
			spaced.append(ch)
		c.fill_text(" ".join(spaced), cx, ty - 14)

		c.fill_style = "#eafdff"
		c.font = "600 20px \"Chakra Petch\", sans-serif"
		c.fill_text(p.title, cx, ty + th + 42)
		c.fill_style = "#7f96aa"
		c.font = "400 12px \"IBM Plex Sans\", sans-serif"
		c.fill_text(p.sub, cx, ty + th + 64)
		if p.charId != null:
			c.fill_style = p.color
			c.font = "600 10px \"Chakra Petch\", sans-serif"
			c.fill_text("PLAYABLE · JOINS THE PARTY", cx, ty + th + 86)
		else:
			c.fill_style = "#5b6e80"
			c.font = "600 10px \"Chakra Petch\", sans-serif"
			c.fill_text("REAGENT · ADDED TO THE COLLECTION", cx, ty + th + 86)
		if g.t > 0.45:
			c.fill_style = "#6f8399"
			c.font = "400 10px \"Chakra Petch\", sans-serif"
			c.global_alpha = 0.5 + 0.5 * sin(time * 4)
			c.fill_text("C L I C K", cx, H - 34)
			c.global_alpha = 1
	c.text_align = "left"
	c.restore()
