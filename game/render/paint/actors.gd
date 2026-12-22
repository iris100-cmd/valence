extends RefCounted
## The player — an atom with its real electron shells, or a molecule when
## bonded — and the particles. Line-for-line ports of the prototype's
## drawPlayer, drawCompound and drawParts. World layer: cam is subtracted
## from x, camY never.

const View := preload("res://render/view.gd")
const Canvas2D := preload("res://render/canvas2d.gd")
const Data := preload("res://core/data.gd")
const People := preload("res://render/paint/people.gd")


static func draw_player(v: View) -> void:
	var c = v.c
	var cam := v.cam
	var time := v.time
	var sim = v.sim
	var player = sim.player
	var px: float = player.x + 11 - cam
	var py: float = player.y + 13
	if player.dead > 0:
		v.glow(px, py, 60, "#ff4d6d", 0.3 * player.dead)
		return
	var ch: Dictionary = sim.char_now()
	var cf: Variant = sim.compound_now()
	# trail
	var n: int = player.trail.size()
	for i in range(n - 1, 0, -1):
		var t = player.trail[i]
		c.save()
		c.global_alpha = (0.18 if player.dash != null else 0.07) * (1.0 - float(i) / n)
		c.fill_style = cf.tint if cf else ch.color
		c.begin_path()
		c.arc(t.x - cam, t.y, ch.r - 2, 0, 6.283)
		c.fill()
		c.restore()

	if cf:
		draw_compound(v, px, py, cf)
		return

	var blink: bool = player.iframe > 0 and int(floorf(time * 24)) % 2 == 0
	var charge_k: float = (1.0 - player.charge / 0.38) if player.charge > 0 else 0.0
	var dashing: bool = player.dash != null

	v.glow(px, py, ch.r * 3.4 + charge_k * 44, "#ff9a72" if charge_k > 0 else ch.color,
		0.3 + charge_k * 0.5 + (0.28 if dashing else 0.0))

	if player.swap_fx > 0:
		var k: float = 1.0 - player.swap_fx / 0.55
		c.save()
		c.global_alpha = (1 - k) * 0.85
		c.stroke_style = ch.color
		c.line_width = 2
		c.begin_path()
		c.arc(px, py, View.lerp(ch.r + 6, ch.r + 46, k), 0, 6.283)
		c.stroke()
		c.restore()

	if v.look == "painted":
		# the painted look: a person, not an atom (render/paint/people.gd)
		if not blink:
			People.draw_player(v, ch)
	else:
		_atom(v, ch, px, py, blink, charge_k)

	if player.flare != null:     # the heavy's flare — stage 2 sets it
		var f: Dictionary = player.flare
		var k2: float = 1 - f.t / f.dur
		c.save()
		c.global_alpha = k2 * 0.9
		var g2 = c.create_radial_gradient(f.x - cam, f.y, f.r * 0.3, f.x - cam, f.y, f.r)
		g2.add_color_stop(0, "rgba(255,255,255,.9)")
		g2.add_color_stop(0.5, "rgba(95,224,200,.5)" if f.col == "#5fe0c8" else "rgba(255,122,89,.5)")
		g2.add_color_stop(1, "rgba(143,231,255,0)")
		c.fill_style = g2
		c.begin_path()
		c.arc(f.x - cam, f.y, f.r, 0, 6.283)
		c.fill()
		c.restore()


## the prototype's atom: its shells, its body, its eyes
static func _atom(v: View, ch: Dictionary, px: float, py: float, blink: bool, charge_k: float) -> void:
	var c = v.c
	var player = v.sim.player
	var sy: float = player.sq
	var sx: float = 1 + (1 - player.sq) * 0.8
	c.save()
	c.translate(px, py)
	c.scale(sx, sy)

	# real electron configuration: 1 shell for H, 2 for O
	var tilt_a: float = -0.3 * player.face
	var ca := cos(tilt_a)
	var sa := sin(tilt_a)
	var shell: Array = []
	for s in ch.shells.size():
		var ne := int(ch.shells[s])
		var orx: float = ch.r + 11 + s * 11
		var ory: float = ch.r * 0.42 + 4 + s * 6
		c.stroke_style = Canvas2D.rgba(190, 235, 255, 0.24 - s * 0.07)
		c.line_width = 1
		c.begin_path()
		c.ellipse(0, 0, orx, ory, tilt_a, 0, 6.283)
		c.stroke()
		for i in ne:
			var a: float = player.phase * (1 - s * 0.3) + i * (6.283 / ne)
			var bx := cos(a) * orx
			var by := sin(a) * ory
			shell.append({"x": bx * ca - by * sa, "y": bx * sa + by * ca, "front": sin(a) > 0})

	for e in shell:
		if not e.front:
			c.save()
			c.global_alpha = 0.6
			c.fill_style = ch.eshell
			c.begin_path()
			c.arc(e.x, e.y, 2.9, 0, 6.283)
			c.fill()
			c.restore()

	if not blink:
		var g = c.create_radial_gradient(-ch.r * 0.24, -ch.r * 0.3, 1, 0, 0, ch.r)
		g.add_color_stop(0, "#ffffff")
		g.add_color_stop(0.45, "#fff2e6" if charge_k > 0 else ch.core)
		g.add_color_stop(1, "#ff9a72" if charge_k > 0 else ch.rim)
		c.fill_style = g
		c.begin_path()
		c.arc(0, 0, ch.r, 0, 6.283)
		c.fill()
		c.fill_style = "#08131f"
		var eo: float = player.face * ch.r * 0.26
		var es: float = ch.r * 0.118
		c.begin_path()
		c.ellipse(eo - ch.r * 0.28, -ch.r * 0.12, es, es * 1.62, 0, 0, 6.283)
		c.fill()
		c.begin_path()
		c.ellipse(eo + ch.r * 0.28, -ch.r * 0.12, es, es * 1.62, 0, 0, 6.283)
		c.fill()

	for e in shell:
		if e.front:
			c.save()
			c.fill_style = "#ffffff"
			c.shadow_color = ch.eshell
			c.shadow_blur = 9
			c.begin_path()
			c.arc(e.x, e.y, 3.2, 0, 6.283)
			c.fill()
			c.restore()
	c.restore()


## Any compound, drawn from its own atom layout. Bonds run from the first
## atom out to the rest, so the shape reads as one thing.
static func draw_compound(v: View, px: float, py: float, cf: Dictionary) -> void:
	var c = v.c
	var time := v.time
	var player = v.sim.player
	var traits: Dictionary = cf.get("traits", {})
	var blink: bool = player.iframe > 0 and int(floorf(time * 24)) % 2 == 0
	var expiring: bool = player.form_t < 3.5 and int(floorf(time * 10)) % 2 == 0
	var tilt: float
	if traits.get("climb", false) and player.climbing:
		tilt = player.climbing * 0.52 + sin(player.wobble * 2) * 0.06
	else:
		tilt = sin(player.wobble) * 0.16 + player.vx * 0.0007

	v.glow(px, py, 66, cf.tint, 0.18 if blink else 0.36)

	c.save()
	c.translate(px, py)
	c.rotate(tilt)
	if blink or expiring:
		c.global_alpha = 0.45

	var A: Array = cf.shape
	var hub: Dictionary = A[0]

	c.line_cap = "round"
	for i in range(1, A.size()):
		c.stroke_style = "rgba(240,252,255,.42)"
		c.line_width = 7
		c.begin_path()
		c.move_to(hub.x, hub.y)
		c.line_to(A[i].x, A[i].y)
		c.stroke()
		c.stroke_style = "rgba(255,255,255,.85)"
		c.line_width = 2.4
		c.begin_path()
		c.move_to(hub.x, hub.y)
		c.line_to(A[i].x, A[i].y)
		c.stroke()

	var ELEMENTS: Dictionary = Data.tables().ELEMENTS
	for i in range(A.size() - 1, -1, -1):
		var a: Dictionary = A[i]
		var el: Dictionary = ELEMENTS.get(a.s, {"color": cf.tint})
		c.fill_style = el.color
		c.begin_path()
		c.arc(a.x, a.y, a.r, 0, 6.283)
		c.fill()
		c.fill_style = "rgba(255,255,255,.4)"
		c.begin_path()
		c.arc(a.x - a.r * 0.26, a.y - a.r * 0.26, a.r * 0.6, 0, 6.283)
		c.fill()

	# still whoever you were, in there
	c.fill_style = "#08131f"
	var eo: float = player.face * hub.r * 0.26
	var es: float = hub.r * 0.115
	c.begin_path()
	c.ellipse(hub.x + eo - hub.r * 0.28, hub.y - hub.r * 0.12, es, es * 1.62, 0, 0, 6.283)
	c.fill()
	c.begin_path()
	c.ellipse(hub.x + eo + hub.r * 0.28, hub.y - hub.r * 0.12, es, es * 1.62, 0, 0, 6.283)
	c.fill()
	c.restore()

	if traits.get("climb", false) and player.climbing:
		c.save()
		c.text_align = "center"
		c.font = "600 11px \"IBM Plex Mono\", monospace"
		c.global_alpha = 0.5 + 0.5 * sin(time * 9)
		c.fill_style = "#8ff3ff"
		c.fill_text("δ−", px - player.climbing * 24, py - 18)
		c.fill_style = "#ff9a72"
		c.fill_text("δ+", px + player.climbing * 22, py + 18)
		c.restore()

	if traits.get("aura", false):
		var r2 := 92.0
		c.save()
		c.global_alpha = 0.12 + 0.06 * sin(time * 4)
		c.fill_style = cf.tint
		c.begin_path()
		c.arc(px, py, r2, 0, 6.283)
		c.fill()
		c.restore()
	if traits.get("armor", false):
		c.save()
		c.global_alpha = 0.3 + 0.12 * sin(time * 3)
		c.stroke_style = cf.tint
		c.line_width = 2
		c.begin_path()
		for i in 6:
			var a := i / 6.0 * 6.283 + time * 0.3
			c.line_to(px + cos(a) * 36, py + sin(a) * 36)
		c.close_path()
		c.stroke()
		c.restore()


static func draw_parts(v: View) -> void:
	var c = v.c
	var cam := v.cam
	for p in v.sim.parts:
		if p.get("ringed", false):
			var k: float = 1 - p.life / p.max
			c.save()
			c.global_alpha = (1 - k) * 0.8
			c.stroke_style = p.color
			c.line_width = 3 * (1 - k) + 1
			c.begin_path()
			c.arc(p.x - cam, p.y, View.lerp(p.r, p.r1, k), 0, 6.283)
			c.stroke()
			c.restore()
			continue
		if p.get("arc", false):     # the attack swoosh — stage 2 makes these
			var k: float = 1 - p.life / p.max
			c.save()
			c.global_alpha = (1 - k) * 0.85
			c.stroke_style = p.get("col", "#8fe7ff")
			c.line_width = (7 if p.kind == 2 else 5) * (1 - k) + 1
			c.line_cap = "round"
			var sc: float = p.get("scale", 1.0)
			var rr := View.lerp((26 if p.kind == 2 else 20) * sc, (58 if p.kind == 2 else 48) * sc, k)
			var a0: float = -1.05 if p.dir > 0 else PI + 1.05
			var a1: float = 1.05 if p.dir > 0 else PI - 1.05
			c.begin_path()
			c.arc(p.x - cam, p.y, rr, minf(a0, a1), maxf(a0, a1), p.dir < 0)
			c.stroke()
			c.restore()
			continue
		var kk: float = p.life / p.max
		c.global_alpha = kk if p.fade else 1.0
		c.fill_style = p.color
		var s: float = p.size * (kk if p.fade else 1.0)
		c.fill_rect(p.x - cam - s / 2, p.y - s / 2, s, s)
		c.global_alpha = 1.0
