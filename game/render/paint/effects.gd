extends RefCounted
## Everything a fight throws around: mage motes, Vesper's beams, zones on the
## ground, water's wave, the status pips over anything afflicted, and the
## bosses' warning stripes. Line-for-line ports of the prototype's drawBolts,
## drawBeams, drawZones, drawWaves, drawStatuses and drawWarns. World layer —
## these run inside translate(0, -camY), so they subtract cam from x and
## never camY.

const View := preload("res://render/view.gd")


static func draw_bolts(v: View) -> void:
	var c = v.c
	var cam := v.cam
	var W := v.W
	for b in v.sim.bolts:
		var sx: float = b.x - cam
		if sx < -40 or sx > W + 40:
			continue
		var p := 0.7 + 0.3 * sin(b.t * 26 + b.get("ph", 0.0))
		v.glow(sx, b.y, 26, b.col, 0.34 * p)
		c.save()
		c.global_alpha = 0.5
		c.fill_style = b.col
		c.begin_path()
		c.ellipse(sx - signf(b.vx) * 9, b.y, 13, 4.5, 0, 0, 6.283)
		c.fill()
		c.global_alpha = 1
		c.fill_style = "#ffffff"
		c.begin_path()
		c.arc(sx, b.y, 4.2 * p, 0, 6.283)
		c.fill()
		c.restore()


static func draw_beams(v: View) -> void:
	var c = v.c
	var cam := v.cam
	for b in v.sim.beams:
		var k := maxf(0, b.life / 0.22)
		c.save()
		c.translate(b.x - cam, b.y)
		c.rotate(b.ang)
		c.global_alpha = 0.35 * k
		c.fill_style = b.col
		c.fill_rect(0, -7 * k, b.len, 14 * k)
		c.global_alpha = k
		c.fill_style = "#ffffff"
		c.fill_rect(0, -1.6 * k, b.len, 3.2 * k)
		c.restore()
		v.glow(b.x - cam, b.y, 30 * k, b.col, 0.3 * k)


static func draw_zones(v: View) -> void:
	var c = v.c
	var cam := v.cam
	var time := v.time
	var W := v.W
	for z in v.sim.zones:
		var sx: float = z.x - cam
		if sx > W + 80 or sx + z.w < -80:
			continue
		var live: bool = z.arm <= 0
		var a: float = minf(1, z.life / 1.2) * ((0.26 + 0.12 * sin(time * 5 + z.x)) if live else 0.16)
		c.save()
		c.global_alpha = a
		c.fill_style = z.col
		c.fill_rect(sx, z.y, z.w, z.h)
		c.global_alpha = a * 2
		c.fill_rect(sx, z.y, z.w, 3)
		if not live:
			# not lit yet — a countdown you can read
			var arm_max: float = z.get("armMax", 0.0)
			if not arm_max:
				arm_max = 1.0          # (z.armMax || 1)
			c.global_alpha = 0.5 + 0.4 * sin(time * 14)
			c.fill_style = "#ffd27a"
			c.fill_rect(sx, z.y + z.h - 3, z.w * (1 - z.arm / arm_max), 3)
		c.restore()
		if live:
			v.glow(sx + z.w / 2, z.y + z.h / 2, maxf(z.w, z.h) * 0.7, z.col, 0.12)


static func draw_waves(v: View) -> void:
	var c = v.c
	var cam := v.cam
	var time := v.time
	for w in v.sim.waves:
		var k: float = w.life / w.max
		var sx: float = w.x - cam
		c.save()
		c.global_alpha = View.clamp(k * 1.3, 0, 0.9)
		var g = c.create_linear_gradient(sx - w.dir * 70, 0, sx + w.dir * 20, 0)
		g.add_color_stop(0, "rgba(63,201,216,0)")
		g.add_color_stop(0.6, "rgba(107,231,245,.55)")
		g.add_color_stop(1, "rgba(234,253,255,.95)")
		c.fill_style = g
		var top: float = w.y - w.h / 2
		var bot: float = w.y + w.h / 2
		var span := bot - top
		c.begin_path()
		var y := top
		while y <= bot:
			var env := sin(((y - top) / span) * PI)
			var bulge := sin(y * 0.05 + time * 14) * 9 * env
			c.line_to(sx + w.dir * (16 * env + bulge), y)
			y += 9
		y = bot
		while y >= top:
			var env := sin(((y - top) / span) * PI)
			c.line_to(sx - w.dir * (86 * env), y)
			y -= 9
		c.close_path()
		c.fill()
		c.restore()


## the little row of pips over anything that has something on it
static func draw_statuses(v: View) -> void:
	var c = v.c
	var cam := v.cam
	var time := v.time
	var STATUS: Dictionary = v.sim.STATUS
	var list: Array = v.sim.enemies.duplicate()
	var boss: Variant = v.sim.boss
	if boss != null and not boss.get("dead", false):
		list.append(boss)
	for e in list:
		var st: Variant = e.get("st")
		if not st:
			continue
		var keys: Array = st.keys().filter(func(k): return st[k] > 0)
		if keys.is_empty():
			continue
		var sx: float = e.x + e.w / 2 - cam
		var sy: float = e.y - 12
		for i in keys.size():
			var k: String = keys[i]
			var x := sx + (i - (keys.size() - 1) / 2.0) * 9
			c.save()
			c.global_alpha = 0.4 + 0.6 * absf(sin(time * 12)) if st[k] < 1 else 1.0
			v.glow(x, sy, 9, STATUS[k].col, 0.5)
			c.fill_style = STATUS[k].col
			c.fill_rect(x - 3, sy - 3, 6, 6)
			c.restore()


static func draw_warns(v: View) -> void:
	var c = v.c
	var cam := v.cam
	var time := v.time
	var W := v.W
	for a in v.sim.warns:
		var sx: float = a.x - cam
		if sx > W + 60 or sx + a.w < -60:
			continue
		c.save()
		if a.fired > 0:
			# the hit itself
			c.global_alpha = View.clamp(a.fired / 0.45, 0, 1) * 0.8
			c.fill_style = a.col
			c.fill_rect(sx, a.y, a.w, a.h)
			c.fill_style = "#ffffff"
			c.global_alpha *= 0.6
			c.fill_rect(sx + 3, a.y, a.w - 6, a.h)
			c.restore()
			continue
		var p := View.clamp(a.t / a.dur, 0, 1)
		# the ground under it
		c.global_alpha = 0.13 + 0.1 * p
		c.fill_style = a.col
		c.fill_rect(sx, a.y, a.w, a.h)
		# filling up from the bottom, so you can read how long you have
		c.global_alpha = 0.3 + 0.35 * p
		c.fill_rect(sx, a.y + a.h * (1 - p), a.w, a.h * p)
		# hard edges, flashing faster as it closes
		c.global_alpha = 0.55 + 0.4 * sin(time * (10 + 26 * p))
		c.fill_rect(sx, a.y, 3, a.h)
		c.fill_rect(sx + a.w - 3, a.y, 3, a.h)
		c.fill_rect(sx, a.y + a.h - 4, a.w, 4)
		# chevrons, so it reads as a warning and not scenery
		c.global_alpha = 0.5 + 0.35 * sin(time * 8)
		c.stroke_style = "#ffffff"
		c.line_width = 2.4
		c.line_cap = "round"
		for k in 3:
			var yy: float = a.y + a.h - 16 - k * 15
			c.begin_path()
			c.move_to(sx + a.w / 2 - 13, yy + 8)
			c.line_to(sx + a.w / 2, yy)
			c.line_to(sx + a.w / 2 + 13, yy + 8)
			c.stroke()
		c.restore()
