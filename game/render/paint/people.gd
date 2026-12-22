extends RefCounted
## The cast as people, for the painted look (render/look.gd has the designs),
## in the style of the board's "character art style" section: Cookie Run
## Kingdom - a head nearly half the height, big eyes full of light, every
## part outlined in a tinted line, hair built of big curls and locks, and an
## ornament that says what the character is made of.
##
## Drawn in code at about 44px tall, posed from what the simulation says the
## body is doing - never the other way round: the box that collides is the
## prototype's 22 x 26, and this stands on its bottom edge. Drawn facing +x
## in a frame whose origin is between the feet, y up the screen negative;
## `face` mirrors it.
##
## Outlines: each part is drawn twice - grown by the line's width in the
## line colour, then itself - so overlapping parts keep a line between them.
## A part made of several pieces (hair, a cloud) draws every piece's line
## first and every fill after, so it reads as one shape with one line round
## it.
##
## The pose: running swings the legs by the distance covered (so the feet
## don't slide) and the arms against them; in the air the legs tuck rising
## and trail falling; a swing takes the weapon arm from behind the head
## through to the front over the swing's own duration; standing, the chest
## rises and falls. Every element keeps a ring of its outer electrons.

const View := preload("res://render/view.gd")
const Look := preload("res://render/look.gd")
const Atmosphere := preload("res://render/paint/atmosphere.gd")

const HIP := -11.5
const SHOULDER := -20.5
const HEAD := Vector2(0.6, -31.0)
const R := 9.2                  # the head
const LINE := 0.75              # the outline's width

## Rendering: every part is shaded in three tones - its colour, a lit edge
## where the light falls on it (up and in front), and a shadow side away
## from it - each edge the part less a copy of itself moved along the light.
## The lit edge takes the colour of the place (the cave's cyan, Firstlight's
## gold), so a figure sits in its light instead of on top of it.
const LIGHT := Vector2(0.55, -0.83)
static var _rim := Color(1.0, 0.97, 0.9)


## the player, standing where the prototype's atom was drawn
static func draw_player(v: View, ch: Dictionary) -> void:
	var p = v.sim.player
	var d: Dictionary = Look.PEOPLE.get(ch.id, Look.PEOPLE.aqua)
	var pose := {
		"x": p.x, "vx": p.vx, "vy": p.vy, "grounded": p.grounded, "face": p.face, "sq": p.sq,
		"atk": 0.0, "dash": p.dash != null, "charge": p.charge > 0, "phase": p.phase,
	}
	if p.atk > 0:
		var dur: float = ch.light.dur2 if p.atk_kind == 2 else ch.light.dur
		pose.atk = clampf(1.0 - p.atk / maxf(dur, 0.01), 0, 1)
		pose.second = p.atk_kind == 2
	pose.rim = rim_for(v)
	draw(v, p.x + 11 - v.cam, p.y + p.h, d, pose, ch)


## the colour of the light where the camera is: the cave's glow, the open
## air, the Ionworks' green, Firstlight's afternoon
static func rim_for(v: View) -> Color:
	var w: Array = Atmosphere._where(v)
	var col := Color("#8ff6ff").lerp(Color("#fff4d6"), w[1]).lerp(Color("#c8ffd8"), w[2])
	return col.lerp(Color("#ffd49a"), w[3])


## someone, feet at (fx, fy) on screen, as `d` designs them and `pose` stands them
static func draw(v: View, fx: float, fy: float, d: Dictionary, pose: Dictionary, ch: Dictionary) -> void:
	var c = v.c
	var t := v.time
	var speed: float = absf(pose.vx) / 288.0
	var running: bool = pose.grounded and absf(pose.vx) > 30
	var ph: float = pose.x * 0.13          # a stride every 48px
	var swing: float = sin(ph) * minf(1.0, speed * 1.3) if running else 0.0
	var bob: float = absf(sin(ph)) * -1.2 if running else sin(t * 2.2) * 0.35
	var lean: float = 0.1 * minf(speed, 1.2) if running else 0.0
	if pose.dash:
		lean = 0.3
	if pose.charge:
		bob += 1.4

	_rim = pose.get("rim", Color(1.0, 0.97, 0.9))
	c.save()
	c.translate(fx, fy)
	var sy: float = pose.sq
	var sx: float = 1 + (1 - pose.sq) * 0.8
	c.scale(pose.face * d.size * sx, d.size * sy)
	# a soft shadow on the ground under them
	c.fill_style = Color(0, 0, 0, 0.3 if pose.grounded else 0.12)
	c.begin_path()
	c.ellipse(0.4, 0.6, 8.5 if pose.grounded else 6.0, 2.0, 0, 0, TAU)
	c.fill()

	# where each leg and arm points (radians from straight down, + forward),
	# and how much its knee or elbow bends
	var legs := [[swing * 0.8, maxf(0, -sin(ph)) * 1.1 if running else 0.0],
		[-swing * 0.8, maxf(0, sin(ph)) * 1.1 if running else 0.0]]
	var arms := [[-swing * 0.8 + 0.15, 0.45], [swing * 0.8 + 0.15, 0.45]]
	if not pose.grounded:
		if pose.vy < 0:
			legs = [[0.8, 1.6], [-0.2, 0.5]]
			arms = [[-1.2, 0.5], [0.6, 0.4]]
		else:
			legs = [[0.4, 0.4], [-0.45, 0.2]]
			arms = [[-0.7, 0.3], [1.0, 0.3]]
	var weapon_arm: Array = arms[0]
	var atk: float = pose.atk
	if atk > 0:
		# from behind the head, through, to the front: quick out, slow to settle
		var e := 1.0 - pow(1.0 - atk, 3)
		var second: bool = pose.get("second", false)
		weapon_arm = [lerpf(-2.6 if not second else 1.6, 1.5 if not second else -0.6, e), 0.1]
		lean += 0.1 * sin(atk * PI)

	var n_ring := _valence(ch)
	_ring(v, d, n_ring, pose, false)
	if "scarf" in d.extra:
		_scarf(v, d, speed, bob)
	if "cape" in d.extra:
		_cape(v, d, speed, pose)

	c.save()
	c.translate(0, bob)
	_leg(v, d, -1.0, legs[1], true)
	c.save()
	_lean(c, lean)
	_hair_part(v, d, "back")
	_arm(v, d, -2.8, arms[1], true, 0.0)
	c.restore()
	_leg(v, d, 1.4, legs[0], false)
	_lean(c, lean)
	_torso(v, d)
	_face(v, d)
	_hair_part(v, d, "front")
	_ornament(v, d, t)
	_arm(v, d, 3.0, weapon_arm, false, atk)
	c.restore()

	_ring(v, d, n_ring, pose, true)
	c.restore()


static func _lean(c, lean: float) -> void:
	c.translate(0, HIP)
	c.rotate(lean)
	c.translate(0, -HIP)


# ── the body ──────────────────────────────────────────────────────────────

static func _leg(v: View, d: Dictionary, x: float, leg: Array, far: bool) -> void:
	var hip := Vector2(x, HIP)
	var knee := hip + Vector2(sin(leg[0]), cos(leg[0])) * 5.6
	var a2: float = leg[0] - leg[1]
	var foot := knee + Vector2(sin(a2), cos(a2)) * 5.2
	var line: Variant = d.line
	_shape(v, _capsule(hip, knee, 2.0), _shade(d.legs, far), line)
	_shape(v, _capsule(knee, foot, 1.8), _shade(d.legs, far), line)
	# a little round boot, toe forward
	_shape(v, _ellipse(foot + Vector2(0.9, -0.6), 2.6, 1.9), _shade(d.boots, far), line, false)


static func _arm(v: View, d: Dictionary, x: float, arm: Array, far: bool, atk: float) -> void:
	var sh := Vector2(x * 0.4, SHOULDER + 1.2)
	var elbow := sh + Vector2(sin(arm[0]), cos(arm[0])) * 4.2
	var a2: float = arm[0] - arm[1]
	var hand := elbow + Vector2(sin(a2), cos(a2)) * 3.8
	var line: Variant = d.line
	if not far and d.weapon != "shield":
		_weapon(v, d, hand, a2, atk)
	var sleeve: Variant = _shade(d.top, far)
	_shape(v, _capsule(sh, elbow, 1.8), sleeve, line)
	_shape(v, _capsule(elbow, hand, 1.5), sleeve, line)
	_shape(v, _ellipse(hand, 1.5, 1.5), _shade(d.skin, far), line, false)
	if not far and d.weapon == "shield":
		_shield(v, d, hand)
	if far and d.weapon == "daggers":
		_weapon(v, d, hand, a2, 0.0)


static func _torso(v: View, d: Dictionary) -> void:
	var c = v.c
	var coat: float = d.coat
	var line: Variant = d.line
	# a small round body; the coat flares below the hips
	var body := PackedVector2Array([Vector2(-3.8, SHOULDER), Vector2(3.6, SHOULDER), Vector2(4.4, HIP),
		Vector2(5.2 + coat * 0.3, HIP + coat), Vector2(-5.4 - coat * 0.4, HIP + coat), Vector2(-4.4, HIP)])
	_shape(v, body, d.top, line)
	# the back half in shadow, inside the line
	_fill(v, PackedVector2Array([Vector2(-3.8, SHOULDER), Vector2(-0.8, SHOULDER), Vector2(-0.6, HIP),
		Vector2(-1.2, HIP + coat), Vector2(-5.4 - coat * 0.4, HIP + coat), Vector2(-4.4, HIP)]), d.top_dk)
	# a belt, and the trim down the front
	c.fill_style = d.trim
	c.fill_rect(-4.4, HIP - 1.3, 8.8, 1.5)
	c.fill_rect(2.0, SHOULDER + 0.8, 1.0, HIP - SHOULDER - 2.0)
	if "armour" in d.extra:
		_shape(v, PackedVector2Array([Vector2(-3.4, SHOULDER + 1.2), Vector2(3.6, SHOULDER + 1.2), Vector2(3.2, HIP - 2.2),
			Vector2(-3.0, HIP - 2.2)]), d.metal, line)
		for sx in [-3.8, 3.4]:
			_shape(v, _ellipse(Vector2(sx, SHOULDER + 0.6), 2.8, 2.1), d.metal, line)
	# the collar
	_shape(v, _ellipse(Vector2(0.2, SHOULDER), 3.6, 1.6), d.trim, line, false)
	# the element's mark, a badge on the chest
	_shape(v, _ellipse(Vector2(1.0, SHOULDER + 4.2), 1.4, 1.4), d.accent, line, false)


static func _face(v: View, d: Dictionary) -> void:
	var c = v.c
	var h := HEAD
	var line: Variant = d.line
	# the face: a soft round head, a little wider than tall, and a neck
	_shape(v, _capsule(Vector2(h.x - 0.2, h.y + 7.0), Vector2(h.x - 0.2, h.y + 10.5), 1.6), _dark(d.skin, 0.9), line, false)
	_shape(v, _ellipse(h + Vector2(0.3, 0.6), R, R * 0.94), d.skin, line)
	# cheeks
	for e in [[4.6, 1.0], [-0.6, 0.75]]:
		c.fill_style = Color(1.0, 0.55, 0.6, 0.35)
		c.begin_path()
		c.ellipse(h.x + e[0], h.y + 4.3, 1.7 * e[1], 0.9, 0, 0, TAU)
		c.fill()
	if "spots" in d.extra:
		# water on the skin, as the board's Aqua has it
		for s in [[6.2, 2.6, 0.55], [7.0, 4.0, 0.4], [-2.4, 3.6, 0.45], [5.4, 5.4, 0.35]]:
			c.fill_style = Color(Color(d.accent), 0.7)
			c.begin_path()
			c.arc(h.x + s[0], h.y + s[1], s[2], 0, TAU)
			c.fill()
	# eyes: big and set low, nearly all iris, a dark lid over each, two lights in it
	for e in [[4.3, 1.0], [-0.4, 0.78]]:
		var ex: float = h.x + e[0]
		var k: float = e[1]
		var ey := h.y + 1.6
		_fill(v, _ellipse(Vector2(ex, ey), 2.1 * k, 2.9), "#ffffff")
		_fill(v, _ellipse(Vector2(ex + 0.1, ey + 0.35), 1.85 * k, 2.55), d.eyes)
		_fill(v, _ellipse(Vector2(ex + 0.15, ey + 1.1), 1.2 * k, 1.5), _dark(d.eyes, 0.55))
		# the upper lashes: a crescent hugging the top of the eye, thick at the outer corner
		var lid := PackedVector2Array()
		for i in 9:
			var a := PI + PI * i / 8.0
			lid.append(Vector2(ex + cos(a) * (2.35 * k), ey + sin(a) * 3.15 + (0.2 if i > 5 else 0.0)))
		for i in 9:
			var a := TAU - PI * i / 8.0
			lid.append(Vector2(ex + cos(a) * (2.0 * k), ey + sin(a) * 2.55))
		_fill(v, lid, d.line)
		_fill(v, _ellipse(Vector2(ex - 0.55 * k, ey - 0.6), 0.8 * k, 0.9), "#ffffff")
		_fill(v, _ellipse(Vector2(ex + 0.8 * k, ey + 1.5), 0.4 * k, 0.4), "#ffffff")
	# a small mouth
	_fill(v, _ellipse(Vector2(h.x + 2.5, h.y + 5.6), 0.7, 0.35), _dark(d.skin, 0.45))


## Hair: each style a list of pieces in head radii about the head's centre -
## ["c", x, y, r] a curl, ["p", x0, y0, x1, y1 ...] a lock - in two parts:
## "back", behind the face, and "front", the fringe over it.
const HAIR := {
	"curly": {
		"back": [["c", -0.3, -0.25, 0.98], ["c", -0.85, 0.2, 0.55], ["c", -0.75, 0.75, 0.45], ["c", -0.25, 0.95, 0.38],
			["c", 0.25, -0.65, 0.7], ["c", 0.75, -0.45, 0.5]],
		"front": [["c", 0.62, -0.58, 0.38], ["c", 0.22, -0.72, 0.4], ["c", -0.2, -0.66, 0.42], ["c", 0.92, -0.18, 0.3],
			["c", 0.98, 0.18, 0.24], ["p", 0.15, -1.0, 0.05, -1.35, 0.3, -1.55, 0.5, -1.42, 0.3, -1.4, 0.22, -1.25, 0.32, -1.0]],
	},
	"spiky": {
		"back": [["c", -0.25, -0.2, 0.98], ["p", -0.9, -0.5, -1.55, -0.2, -1.0, 0.1], ["p", -0.7, -0.9, -1.3, -1.25, -0.4, -1.0],
			["p", -0.1, -1.0, -0.2, -1.6, 0.35, -1.0], ["p", 0.4, -0.95, 0.85, -1.45, 0.85, -0.7]],
		"front": [["p", 0.2, -0.95, 1.25, -0.75, 0.75, -0.35], ["p", 0.55, -0.75, 1.35, -0.1, 0.95, 0.05],
			["p", -0.15, -0.95, 0.25, -0.2, 0.45, -0.85]],
	},
	"long": {
		"back": [["c", -0.25, -0.2, 1.0], ["p", -1.05, -0.2, -0.2, -0.3, 0.3, 1.9, -0.6, 2.25, -1.25, 1.8], ["c", -0.75, 1.9, 0.55]],
		"front": [["c", 0.55, -0.6, 0.42], ["c", 0.1, -0.75, 0.42], ["p", 0.8, -0.45, 1.05, 0.6, 0.75, 0.9, 0.6, -0.1],
			["p", -0.3, -0.8, 0.2, -0.3, -0.5, 0.1]],
	},
	"soft": {
		"back": [["c", -0.25, -0.2, 1.0], ["c", -0.8, 0.45, 0.55], ["c", -0.35, 0.85, 0.4]],
		"front": [["c", 0.55, -0.6, 0.42], ["c", 0.12, -0.75, 0.42], ["c", -0.3, -0.7, 0.4], ["c", 0.9, -0.15, 0.3]],
	},
	"short": {
		"back": [["c", -0.22, -0.25, 0.98], ["c", 0.3, -0.62, 0.62]],
		"front": [["p", 0.0, -0.95, 1.05, -0.62, 0.75, -0.25, 0.4, -0.5, 0.15, -0.2], ["c", -0.25, -0.72, 0.4]],
	},
	"swept": {
		"back": [["c", -0.25, -0.2, 0.98], ["p", -0.9, -0.3, -1.6, 0.1, -1.0, 0.45]],
		"front": [["p", -0.4, -0.95, 1.3, -0.75, 0.7, -0.05, 0.3, -0.55]],
	},
	"wavy": {
		"back": [["c", -0.25, -0.2, 1.02], ["c", -0.95, 0.4, 0.55], ["c", -0.85, 1.0, 0.5], ["c", -0.4, 1.35, 0.42],
			["c", 0.35, -0.7, 0.62]],
		"front": [["c", 0.6, -0.6, 0.4], ["c", 0.18, -0.74, 0.4], ["c", -0.25, -0.7, 0.4], ["c", 0.95, -0.1, 0.3],
			["c", 1.0, 0.35, 0.26]],
	},
	"bob": {
		"back": [["c", -0.25, -0.2, 1.0], ["c", -0.85, 0.5, 0.48], ["p", -1.0, 0.4, -0.1, 0.9, -0.9, 1.0]],
		"front": [["p", -0.4, -0.95, 1.1, -0.7, 1.05, 0.55, 0.8, 0.6, 0.75, -0.25, 0.1, -0.45]],
	},
	"flowing": {
		"back": [["c", -0.25, -0.2, 1.05], ["c", -1.0, 0.45, 0.62], ["c", -0.9, 1.15, 0.58], ["c", -0.45, 1.65, 0.5],
			["c", -1.15, 1.7, 0.45], ["c", 0.4, -0.65, 0.65]],
		"front": [["c", 0.62, -0.58, 0.42], ["c", 0.2, -0.75, 0.42], ["c", -0.25, -0.7, 0.42], ["c", 0.98, -0.12, 0.32],
			["c", 1.02, 0.35, 0.3], ["c", 0.95, 0.8, 0.26]],
	},
}


static func _hair_part(v: View, d: Dictionary, part: String) -> void:
	if "hood" in d.extra:
		if part == "back":
			_group(v, [_ellipse(HEAD + Vector2(-0.9, 0.0), R * 1.12, R * 1.08)], d.top_dk, d.line)
		else:
			_hood_front(v, d)
		return
	var style: Dictionary = HAIR.get(d.hair_style, HAIR.soft)
	var shapes: Array = []
	for s in style[part]:
		shapes.append(_piece(s))
	if part == "front":
		# the fringe's shadow on the forehead
		var face := _ellipse(HEAD + Vector2(0.3, 0.6), R, R * 0.94)
		var down := Transform2D(0.0, Vector2(-0.5, 1.6))
		for sh in shapes:
			for p in Geometry2D.intersect_polygons(face, down * sh):
				_fill(v, p, Color(_dark(d.skin, 0.78), 0.85))
	_group(v, shapes, d.hair_dk if part == "back" else d.hair, d.line)
	if part == "front":
		# the shine across the crown
		var c = v.c
		c.fill_style = d.hair_hi
		c.begin_path()
		c.ellipse(HEAD.x + 0.25 * R, HEAD.y - 0.62 * R, R * 0.42, R * 0.12, -0.25, 0, TAU)
		c.fill()


static func _hood_front(v: View, d: Dictionary) -> void:
	var h := HEAD
	var pts := PackedVector2Array([h + Vector2(-1.15, 0.5) * R, h + Vector2(-1.05, -0.6) * R, h + Vector2(-0.4, -1.12) * R,
		h + Vector2(0.55, -1.05) * R, h + Vector2(1.08, -0.4) * R, h + Vector2(1.02, 0.05) * R, h + Vector2(0.7, -0.35) * R,
		h + Vector2(0.0, -0.5) * R, h + Vector2(-0.45, -0.1) * R, h + Vector2(-0.6, 0.85) * R])
	_shape(v, pts, d.top, d.line)
	# a lock of hair escaping under the brim
	_shape(v, PackedVector2Array([h + Vector2(0.15, -0.48) * R, h + Vector2(0.75, -0.32) * R, h + Vector2(0.4, 0.05) * R]),
		d.hair, d.line)


static func _piece(s: Array) -> PackedVector2Array:
	if s[0] == "c":
		return _ellipse(HEAD + Vector2(s[1], s[2]) * R, s[3] * R, s[3] * R)
	var pts := PackedVector2Array()
	for i in range(1, s.size(), 2):
		pts.append(HEAD + Vector2(s[i], s[i + 1]) * R)
	return pts


## what the character's made of, worn on the head
static func _ornament(v: View, d: Dictionary, t: float) -> void:
	var h := HEAD
	match d.get("ornament", ""):
		"shell":
			# a seashell clip low in the curls, behind the ear
			var p := h + Vector2(-0.62, 0.2) * R
			var fan := PackedVector2Array([p])
			for i in 9:
				var a := -2.4 + i * 0.3
				fan.append(p + Vector2(cos(a), sin(a)) * (2.6 if i % 2 == 0 else 2.3))
			_shape(v, fan, "#ffe6ea", d.line)
			var c = v.c
			c.fill_style = Color("#f2a7b8")
			for i in 4:
				var a := -2.1 + i * 0.5
				c.begin_path()
				c.move_to(p.x, p.y)
				c.line_to(p.x + cos(a - 0.06) * 2.2, p.y + sin(a - 0.06) * 2.2)
				c.line_to(p.x + cos(a + 0.06) * 2.2, p.y + sin(a + 0.06) * 2.2)
				c.close_path()
				c.fill()
		"flame":
			var flick := sin(t * 11.0) * 0.6
			_shape(v, PackedVector2Array([h + Vector2(0.1, -1.0) * R, h + Vector2(0.45 + flick * 0.05, -1.75) * R,
				h + Vector2(0.75, -1.0) * R]), "#ffd36b", d.line)
		"cloud":
			_group(v, [_ellipse(h + Vector2(-0.6, -0.9) * R, 2.4, 1.8), _ellipse(h + Vector2(-0.2, -1.05) * R, 2.8, 2.2),
				_ellipse(h + Vector2(0.25, -0.95) * R, 2.2, 1.7)], "#e8fffb", d.line)
		"halo":
			var c = v.c
			c.save()
			c.stroke_style = Color(Color(d.accent), 0.85)
			c.line_width = 0.9
			c.begin_path()
			c.ellipse(h.x - 0.5, h.y - R * 1.05, R * 0.65, R * 0.18, -0.2, 0, TAU)
			c.stroke()
			c.restore()
		"lattice":
			# a diamond clip at the side - carbon, pressed
			var p := h + Vector2(-0.55, -0.35) * R
			_shape(v, PackedVector2Array([p + Vector2(0, -2.2), p + Vector2(1.6, 0), p + Vector2(0, 2.2), p + Vector2(-1.6, 0)]),
				d.metal, d.line)
		"crown":
			for i in 3:
				var x := -0.45 + i * 0.35
				_shape(v, PackedVector2Array([h + Vector2(x - 0.12, -0.92) * R, h + Vector2(x, -1.3 - (0.12 if i == 1 else 0.0)) * R,
					h + Vector2(x + 0.12, -0.92) * R]), d.metal, d.line)
		"star":
			var p := h + Vector2(-0.6, -0.6) * R
			var star := PackedVector2Array()
			for i in 10:
				var a := -PI / 2 + i * PI / 5
				star.append(p + Vector2(cos(a), sin(a)) * (2.4 if i % 2 == 0 else 1.0))
			_shape(v, star, d.accent, d.line)


# ── what they wear behind them ────────────────────────────────────────────

## a scarf trailing in the wind. Aqua's is water: clear, with light in it and
## bubbles coming off it, like the Sea Fairy on the board
static func _scarf(v: View, d: Dictionary, speed: float, bob: float) -> void:
	var c = v.c
	var t := v.time
	var reach := 3.2 + speed * 2.6
	var water: bool = d.get("scarf_water", false)
	var top := PackedVector2Array()
	var bot := PackedVector2Array()
	var mid: Array = []
	for i in 7:
		var k := float(i) / 6.0
		var wave := sin(t * 8.0 - i * 0.9) * (0.4 + k * 1.8)
		var p := Vector2(-2.0 - i * reach, SHOULDER + 0.5 + bob + i * (1.4 - speed * 0.8) + wave)
		var w := 2.1 * (1.0 - k * 0.5)
		top.append(p + Vector2(0, -w))
		bot.insert(0, p + Vector2(0, w))
		mid.append(p)
	var pts := top + bot
	var accent := Color(d.accent)
	if water:
		_shape(v, pts, Color(accent, 0.72), Color(Color(d.line), 0.6), false)
		# the light running along it
		c.fill_style = Color(1, 1, 1, 0.65)
		for i in range(1, mid.size() - 1, 2):
			c.begin_path()
			c.ellipse(mid[i].x, mid[i].y - 0.7, 1.4, 0.4, 0, 0, TAU)
			c.fill()
		# and bubbles leaving the end of it
		for i in 3:
			var age := fmod(t * 0.9 + i * 0.33, 1.0)
			var b: Vector2 = mid[mid.size() - 1] + Vector2(-age * 6.0 - i, -age * 7.0 + sin(t * 3 + i) * 1.0)
			c.fill_style = Color(1, 1, 1, 0.5 * (1.0 - age))
			c.begin_path()
			c.arc(b.x, b.y, 0.6 + age * 0.6, 0, TAU)
			c.fill()
	else:
		_shape(v, pts, accent, d.line, false)
	# wrapped round the neck
	_shape(v, _ellipse(Vector2(0.0, SHOULDER - 0.4), 4.0, 1.8), Color(accent, 0.9 if water else 1.0), d.line, false)


static func _cape(v: View, d: Dictionary, speed: float, pose: Dictionary) -> void:
	var t := v.time
	var flare := 2.0 + speed * 5.0 + (5.0 if not pose.grounded and pose.vy > 0 else 0.0)
	var wave := sin(t * 5.0) * 1.0
	_shape(v, PackedVector2Array([Vector2(-3.4, SHOULDER - 0.3), Vector2(2.0, SHOULDER - 0.3), Vector2(-0.5, HIP + 3.5),
		Vector2(-4.5 - flare, HIP + 7 + wave), Vector2(-7.5 - flare * 1.2, HIP + 1.5 - wave)]), d.top_dk, d.line)
	_fill(v, PackedVector2Array([Vector2(-3.4, SHOULDER - 0.3), Vector2(-1.4, SHOULDER), Vector2(-4.0 - flare * 0.6, HIP + 6 + wave),
		Vector2(-7.0 - flare * 1.1, HIP + 1.8 - wave)]), d.trim)


# ── what they carry ───────────────────────────────────────────────────────

static func _weapon(v: View, d: Dictionary, hand: Vector2, a: float, atk: float) -> void:
	var c = v.c
	var dir := Vector2(sin(a), cos(a))
	var line: Variant = d.line
	match d.weapon:
		"sword", "greatsword", "rapier":
			# lowered, point forward, at rest; in a swing it carries on the arm's line
			var bd := dir.rotated(-0.9) if atk <= 0 else dir
			var length: float = {"sword": 12.0, "greatsword": 16.0, "rapier": 14.0}[d.weapon]
			var width: float = {"sword": 1.4, "greatsword": 2.3, "rapier": 0.6}[d.weapon]
			var tip: Vector2 = hand + bd * length
			var n := Vector2(-bd.y, bd.x)
			_shape(v, PackedVector2Array([hand + n * width, tip + n * 0.15, tip + bd * 0.6, tip - n * 0.15, hand - n * width]),
				d.metal, line)
			# the light down the blade
			_fill(v, PackedVector2Array([hand + n * width * 0.3 + bd * 2, tip - bd * 1.5, hand + bd * 2]), Color(1, 1, 1, 0.7))
			_shape(v, _capsule(hand - n * 2.4, hand + n * 2.4, 0.7), d.trim, line, false)
		"daggers", "hook":
			var bd := dir.rotated(-1.2) if atk <= 0 else dir
			var tip := hand + bd * 6.0
			var n := Vector2(-bd.y, bd.x)
			_shape(v, PackedVector2Array([hand + n * 1.0, tip, hand - n * 1.0]), d.metal, line)
			if d.weapon == "hook":
				_shape(v, PackedVector2Array([tip, tip + n * 2.4 - bd * 1.0, tip - bd * 1.4]), d.metal, line)
		"staff":
			var top := hand + Vector2(0.6, -12.5)
			_shape(v, _capsule(hand + Vector2(-0.4, 6.0), top, 0.8), d.trim, line)
			_shape(v, _ellipse(top + Vector2(0, -1.0), 2.2, 2.2), d.accent, line)
		"orb":
			v.glow(hand.x + 1.5, hand.y - 1.0, 7.0, d.accent, 0.5)
			_shape(v, _ellipse(hand + Vector2(1.5, -1.0), 2.2, 2.2), d.metal, line)
		"flask":
			_shape(v, PackedVector2Array([hand + Vector2(-1.6, -1), hand + Vector2(1.6, -1), hand + Vector2(2.2, 3),
				hand + Vector2(-2.2, 3)]), d.accent, line)
			_shape(v, PackedVector2Array([hand + Vector2(-0.7, -3), hand + Vector2(0.7, -3), hand + Vector2(0.7, -1),
				hand + Vector2(-0.7, -1)]), d.trim, line)


static func _shield(v: View, d: Dictionary, hand: Vector2) -> void:
	var c = v.c
	# a lattice shield, carbon's four bonds across it
	var p := hand + Vector2(1.0, -1.5)
	_shape(v, PackedVector2Array([p + Vector2(-4.6, -5.5), p + Vector2(4.6, -5.5), p + Vector2(4.0, 2.8), p + Vector2(0, 7.0),
		p + Vector2(-4.0, 2.8)]), d.metal, d.line)
	c.fill_style = d.top_dk
	c.fill_rect(p.x - 0.6, p.y - 5.5, 1.2, 12)
	c.fill_rect(p.x - 4.6, p.y - 1.4, 9.2, 1.2)


# ── the electrons ─────────────────────────────────────────────────────────

## how many electrons the outer shell holds (at most four turn round anyone)
static func _valence(ch: Dictionary) -> int:
	var shells: Array = ch.get("shells", [1])
	return clampi(int(shells[shells.size() - 1]), 1, 4)


## the ring, tilted, about the waist: its back half before the body, its
## front half after
static func _ring(v: View, d: Dictionary, n: int, pose: Dictionary, front: bool) -> void:
	var c = v.c
	var cy := SHOULDER + 5.0
	var rx := 12.5
	var ry := 3.4
	c.save()
	c.global_alpha = 0.5 if front else 0.3
	c.stroke_style = d.accent
	c.line_width = 0.6
	c.begin_path()
	c.ellipse(0, cy, rx, ry, -0.18, 0.0 if front else PI, PI if front else TAU)
	c.stroke()
	c.restore()
	for i in n:
		var a: float = pose.phase * 0.8 + i * TAU / n
		if (sin(a) > 0) != front:
			continue
		var e := Vector2(cos(a) * rx, sin(a) * ry).rotated(-0.18) + Vector2(0, cy)
		if front:
			# a soft glow and a bright middle: plain fills, which go out with the rest
			_fill(v, _ellipse(e, 3.2, 3.2), Color(Color(d.accent), 0.3))
			_fill(v, _ellipse(e, 1.4, 1.4), "#ffffff")
		else:
			_fill(v, _ellipse(e, 1.4, 1.4), Color(Color(d.accent), 0.55))


# ── shapes ────────────────────────────────────────────────────────────────

## a shape with its line round it (shaded, unless it's too small to show it)
static func _shape(v: View, pts: PackedVector2Array, col: Variant, line: Variant, shade := true) -> void:
	_group(v, [pts], col, line, shade)


## several shapes as one: all their lines, then each one filled and shaded
## in turn (so where curls overlap, each later curl's shading sits on the
## one before - which is what makes curls look like curls)
static func _group(v: View, shapes: Array, col: Variant, line: Variant, shade := true) -> void:
	for s in shapes:
		for grown in Geometry2D.offset_polygon(s, LINE, Geometry2D.JOIN_ROUND):
			_fill(v, grown, line)
	var base := Color(col) if col is String else col as Color
	if not shade:
		for s in shapes:
			_fill(v, s, base)
		return
	var lit := Color(base.lerp(_rim, 0.5), base.a)
	var shadow := Color(base.r * 0.68, base.g * 0.72, base.b * 0.82, base.a)
	var away := Transform2D(0.0, -LIGHT * 0.9)
	var toward := Transform2D(0.0, LIGHT * 1.7)
	for s in shapes:
		_fill(v, s, base)
		for p in Geometry2D.clip_polygons(s, toward * s):
			_fill(v, p, shadow)
		for p in Geometry2D.clip_polygons(s, away * s):
			_fill(v, p, lit)


static func _fill(v: View, pts: PackedVector2Array, col: Variant) -> void:
	var c = v.c
	c.fill_style = col
	c.fill_points(pts)


## shapes are built from these, scaled and placed natively (Transform2D *
## PackedVector2Array) rather than point by point in script
static var _circle := PackedVector2Array()
static var _half := PackedVector2Array()


static func _units() -> void:
	for i in 12:
		_circle.append(Vector2.from_angle(TAU * i / 12))
	for i in 5:
		_half.append(Vector2.from_angle(PI / 2 - PI * i / 4.0))


static func _ellipse(o: Vector2, rx: float, ry: float) -> PackedVector2Array:
	if _circle.is_empty():
		_units()
	return Transform2D(Vector2(rx, 0), Vector2(0, ry), o) * _circle


## a limb: a bar with round ends, from a to b - a half circle round each end
static func _capsule(a: Vector2, b: Vector2, r: float) -> PackedVector2Array:
	if _half.is_empty():
		_units()
	var dvec := b - a
	if dvec.length() < 0.001:
		dvec = Vector2(0, 1)
	var ang := dvec.angle()
	var pts := Transform2D(ang, Vector2(r, r), 0.0, b) * _half
	pts.append_array(Transform2D(ang + PI, Vector2(r, r), 0.0, a) * _half)
	return pts


static func _shade(col: Variant, far: bool) -> Variant:
	return _dark(col, 0.8) if far else col


static func _dark(col: Variant, k: float) -> Color:
	var c := Color(col) if col is String else col as Color
	return Color(c.r * k, c.g * k, c.b * k, c.a)
