extends RefCounted
## What you fight: radicals and drifters, the Oxidizer, Brine, and what they
## leave behind — electrons and H⁺ ions. Line-for-line ports of the
## prototype's drawEnemy, drawBrine, drawBoss, drawDrops and drawIons.
## World layer — these run inside translate(0, -camY), so they subtract cam
## from x and never camY.
##
## Every constructor in the prototype sets flash, phase, pulse and the rest,
## so they are read with .get() only to stay safe; where JavaScript's
## undefined would have behaved differently (undefined <= 0 is false), the
## read keeps that behaviour.

const View := preload("res://render/view.gd")


## the prototype's loop in step(): for (const e of enemies) drawEnemy(e)
static func draw_enemies(v: View) -> void:
	for e in v.sim.enemies:
		draw_enemy(v, e)


static func draw_enemy(v: View, e: Dictionary) -> void:
	var c = v.c
	var cam := v.cam
	var W := v.W
	var cx: float = e.x + e.w / 2 - cam
	var cy: float = e.y + e.h / 2
	if cx < -80 or cx > W + 80:
		return
	var r: float = e.w / 2
	var flash: Variant = e.get("flash")
	var lit: bool = flash != null and flash > 0          # e.flash > 0
	var unlit: bool = flash != null and flash <= 0       # e.flash <= 0 (false when undefined)
	var phase: float = e.get("phase", 0.0)
	v.glow(cx, cy, r * 3.2, "#ffffff" if lit else "#b45cff", 0.28)

	# erratic unpaired electron
	var oa: float = phase * (1.5 if e.kind == "drifter" else 1.1)
	var wob := sin(phase * 2.6) * 5
	c.save()
	c.stroke_style = "rgba(180,92,255,.3)"
	c.line_width = 1
	c.begin_path()
	c.ellipse(cx, cy, r + 11 + wob, r + 4, phase * 0.4, 0, 6.283)
	c.stroke()
	c.restore()

	# jagged nucleus
	c.save()
	c.translate(cx, cy)
	c.begin_path()
	var spikes := 9
	for i in spikes:
		var a := float(i) / spikes * 6.283 + phase * 0.3
		var rr := r * (0.74 if i % 2 else 1.06) + sin(phase * 3 + i) * 1.4
		c.line_to(cos(a) * rr, sin(a) * rr)
	c.close_path()
	if lit:
		c.fill_style = "#ffffff"
	else:
		var g = c.create_radial_gradient(-2, -3, 1, 0, 0, r * 1.1)
		g.add_color_stop(0, "#e0b6ff")
		g.add_color_stop(0.5, "#8b3bd6")
		g.add_color_stop(1, "#4a1370")
		c.fill_style = g
	c.fill()
	# angry slits
	if unlit:
		c.stroke_style = "#ff4d6d"
		c.line_width = 2
		c.line_cap = "round"
		c.begin_path()
		c.move_to(-5.5, -3)
		c.line_to(-1.5, -0.5)
		c.move_to(5.5, -3)
		c.line_to(1.5, -0.5)
		c.stroke()
	c.restore()

	# unpaired electron dot
	var ex := cx + cos(oa) * (r + 11 + wob)
	var ey := cy + sin(oa) * (r + 4)
	c.save()
	c.fill_style = "#ff4d6d"
	c.shadow_color = "#ff4d6d"
	c.shadow_blur = 9
	c.begin_path()
	c.arc(ex, ey, 3, 0, 6.283)
	c.fill()
	c.restore()

	# hp pips
	if e.hp < e.maxhp:
		var i := 0
		while i < e.maxhp:
			c.fill_style = "#ff4d6d" if i < e.hp else "rgba(255,77,109,.2)"
			c.fill_rect(cx - e.maxhp * 3 + i * 6, cy - r - 12, 4, 2)
			i += 1


## Brine, drawn as a chlorine atom that is one short and cannot stop
## thinking about it: a green core, three shells, and a gap in the outer
## one that she keeps turning towards you.
static func draw_brine(v: View) -> void:
	var c = v.c
	var cam := v.cam
	var time := v.time
	var player = v.sim.player
	var b: Dictionary = v.sim.boss
	var cx: float = b.x + b.w / 2 - cam
	var cy: float = b.y + b.h / 2
	var r: float = b.w / 2
	var t: float = b.get("t", 0.0)
	var phase: float = b.get("phase", 0.0)
	var flash: Variant = b.get("flash")
	var lit: bool = flash != null and flash > 0
	var unlit: bool = flash != null and flash <= 0
	var tele: bool = (b.state == "lunge" and t > 0) or (b.state == "siphon" and t > 0)
	var pulling: bool = b.state == "siphon" and b.get("siphon", 0.0) > 0
	v.glow(cx, cy, r * 3.6, "#ffffff" if lit else ("#eaff8a" if tele else b.col),
		0.42 + 0.2 * sin(time * 28) if tele else (0.42 if pulling else 0.28))

	# the pull, drawn as rings closing in on her
	if pulling:
		c.save()
		for i in 3:
			var q := fmod(time * 1.5 + i / 3.0, 1.0)
			c.global_alpha = 0.30 * (1 - q)
			c.stroke_style = "#cfff7a"
			c.line_width = 3
			c.begin_path()
			c.arc(cx, cy, 40 + q * 250, 0, 6.283)
			c.stroke()
		c.restore()

	# shells — the outer one has a gap, and the gap faces you
	c.save()
	c.line_width = 1.4
	for i in 3:
		var rot := phase * (0.3 + i * 0.2) + i * 1.7
		var rr := r + 14 + i * 10
		if i == 2:
			var face := gap_face(v.sim.faithful, player.x + 11, player.y + 13, cx + cam, cy, rot, cam)
			c.stroke_style = "rgba(207,255,122,.6)"
			c.begin_path()
			c.ellipse(cx, cy, rr, rr * 0.82, rot, face + 0.55, face - 0.55 + 6.283)
			c.stroke()
		else:
			c.stroke_style = "rgba(159,217,63,.30)"
			c.begin_path()
			c.ellipse(cx, cy, rr, rr * 0.82, rot, 0, 6.283)
			c.stroke()
	c.restore()

	# the body
	c.save()
	c.translate(cx, cy)
	c.begin_path()
	for i in 15:
		var a := i / 15.0 * 6.283 + phase * 0.18
		var rr := r * (0.74 if i % 2 else 1.05) + sin(phase * 2.4 + i) * 2
		c.line_to(cos(a) * rr, sin(a) * rr)
	c.close_path()
	if lit:
		c.fill_style = "#ffffff"
	else:
		var g = c.create_radial_gradient(-6, -8, 2, 0, 0, r * 1.15)
		g.add_color_stop(0, "#f6ffd0" if tele else "#e4ff9c")
		g.add_color_stop(0.45, "#c8f24a" if tele else "#7fae2a")
		g.add_color_stop(1, "#243a10")
		c.fill_style = g
	c.fill()
	if unlit:
		# hollow eyes, and they are on your electrons
		c.fill_style = "#20300f"
		c.begin_path()
		c.ellipse(-9, -3, 3.6, 5.2 if pulling else 3.4, 0, 0, 6.283)
		c.fill()
		c.begin_path()
		c.ellipse(9, -3, 3.6, 5.2 if pulling else 3.4, 0, 0, 6.283)
		c.fill()
	c.restore()

	# the seven she has, orbiting; the eighth space is empty and obvious
	for i in 7:
		var a := phase * (0.8 + (i % 3) * 0.3) + i * 0.9
		var rr := r + 14 + (i % 3) * 10
		var ex := cx + cos(a) * rr
		var ey := cy + sin(a) * rr * 0.82
		c.save()
		c.fill_style = "#cfff7a"
		c.shadow_color = "#cfff7a"
		c.shadow_blur = 8
		c.begin_path()
		c.arc(ex, ey, 3, 0, 6.283)
		c.fill()
		c.restore()


static func draw_boss(v: View) -> void:
	var c = v.c
	var cam := v.cam
	var time := v.time
	var boss: Variant = v.sim.boss
	if boss == null or boss.get("dead", false):
		return
	if boss.get("who") == "brine":
		draw_brine(v)
		return
	var cx: float = boss.x + boss.w / 2 - cam
	var cy: float = boss.y + boss.h / 2
	var r: float = boss.w / 2
	var phase: float = boss.get("phase", 0.0)
	var flash: Variant = boss.get("flash")
	var lit: bool = flash != null and flash > 0
	var unlit: bool = flash != null and flash <= 0
	var telegraph: bool = boss.state == "charge" and boss.get("t", 0.0) > 0
	var col: String = boss.get("col") if boss.get("col") else "#b45cff"
	v.glow(cx, cy, r * 3.4, "#ff4d6d" if telegraph else ("#ffffff" if lit else col),
		0.4 + 0.2 * sin(time * 30) if telegraph else 0.3)

	# three erratic shells
	c.save()
	c.stroke_style = "rgba(180,92,255,.28)"
	c.line_width = 1.2
	for i in 3:
		var rot := phase * (0.4 + i * 0.25) + i * 2.1
		c.begin_path()
		c.ellipse(cx, cy, r + 16 + i * 9, r + 3 + i * 4, rot, 0, 6.283)
		c.stroke()
	c.restore()

	c.save()
	c.translate(cx, cy)
	c.begin_path()
	for i in 13:
		var a := i / 13.0 * 6.283 + phase * 0.22
		var rr := r * (0.7 if i % 2 else 1.08) + sin(phase * 2 + i) * 2.4
		c.line_to(cos(a) * rr, sin(a) * rr)
	c.close_path()
	if lit:
		c.fill_style = "#ffffff"
	else:
		var g = c.create_radial_gradient(-6, -8, 2, 0, 0, r * 1.15)
		g.add_color_stop(0, "#ffd0d8" if telegraph else "#d9a6ff")
		g.add_color_stop(0.45, "#ff4d6d" if telegraph else "#7a26bd")
		g.add_color_stop(1, "#2c0a4a")
		c.fill_style = g
	c.fill()
	if unlit:
		c.stroke_style = "#ff4d6d"
		c.line_width = 3.4
		c.line_cap = "round"
		c.begin_path()
		c.move_to(-16, -8)
		c.line_to(-5, -1)
		c.move_to(16, -8)
		c.line_to(5, -1)
		c.stroke()
	c.restore()

	for i in 3:
		var a := phase * (0.9 + i * 0.5) + i * 2.1
		var ex := cx + cos(a) * (r + 16 + i * 9)
		var ey := cy + sin(a) * (r + 3 + i * 4)
		c.save()
		c.fill_style = "#ff4d6d"
		c.shadow_color = "#ff4d6d"
		c.shadow_blur = 10
		c.begin_path()
		c.arc(ex, ey, 3.4, 0, 6.283)
		c.fill()
		c.restore()

	var pulse: Variant = boss.get("pulse")
	if pulse:
		c.save()
		c.global_alpha = View.clamp(1 - pulse.r / 300.0, 0, 1)
		c.stroke_style = "#b45cff"
		c.line_width = 5
		c.begin_path()
		c.arc(cx, cy, pulse.r, 0, 6.283)
		c.stroke()
		c.stroke_style = "rgba(255,77,109,.6)"
		c.line_width = 2
		c.begin_path()
		c.arc(cx, cy, pulse.r - 9, 0, 6.283)
		c.stroke()
		c.restore()


static func draw_drops(v: View) -> void:
	var c = v.c
	var cam := v.cam
	var time := v.time
	var W := v.W
	for d in v.sim.drops:
		if d.get("got", false):
			continue
		var sx: float = d.x - cam
		if sx < -20 or sx > W + 20:
			continue
		var p := 0.6 + 0.4 * sin(time * 7 + d.get("ph", 0.0))
		v.glow(sx, d.y, 15, "#4fd6e0", 0.35 * p)
		c.fill_style = "#c9fbff"      # set before save() in the original, so it outlives the restore
		c.save()
		c.shadow_color = "#4fd6e0"
		c.shadow_blur = 10
		c.begin_path()
		c.arc(sx, d.y, 3.2, 0, 6.283)
		c.fill()
		c.restore()


static func draw_ions(v: View) -> void:
	var c = v.c
	var cam := v.cam
	var time := v.time
	var W := v.W
	for io in v.sim.ions:
		if io.get("got", false):
			continue
		var sx: float = io.x - cam
		if sx < -40 or sx > W + 40:
			continue
		var yy: float = io.y + sin(time * 2.2 + io.get("ph", 0.0)) * 7
		v.glow(sx, yy, 34, "#ff7a59", 0.45)
		var pg = c.create_radial_gradient(sx - 2, yy - 3, 1, sx, yy, 10)
		pg.add_color_stop(0, "#fff2ea")
		pg.add_color_stop(0.5, "#ff9a72")
		pg.add_color_stop(1, "#c73e1d")
		c.fill_style = pg
		c.begin_path()
		c.arc(sx, yy, 10, 0, 6.283)
		c.fill()
		c.save()
		c.text_align = "center"
		c.fill_style = "#3a0f06"
		c.font = "700 11px \"Chakra Petch\", sans-serif"
		c.fill_text("+", sx, yy + 4)
		c.restore()


## Where the gap in Brine's outer shell goes, as a parameter on that shell (an
## ellipse squashed to .82 and spun by `rot`), for a boss centred at world
## (bx, by), a player at world (px, py), and the camera at cam.
static func gap_face(faithful: bool, px: float, py: float, bx: float, by: float, rot: float, cam: float) -> float:
	if faithful:
		# the prototype's expression, literally — cx was already on screen, so
		# the x term works out to px - 2·bx + 2·cam; and the spin never came off
		var cx := bx - cam
		return atan2(py - by, px - (cx + cam) + cam - cx)
	# AMENDMENT — "the gap faces you", as the comment always said. This is the
	# exact parameter whose point on the spun, squashed shell lies towards the
	# player.
	var a := atan2(py - by, px - bx) - rot
	return atan2(sin(a) / 0.82, cos(a))
