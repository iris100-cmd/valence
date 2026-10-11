extends RefCounted
## A more physical trap search than reach.gd — which is the prototype's own
## (prototype/tests/reach.js), kept as it is so the port can be held to the
## prototype's verdict. Two things reach.js can't see, and both hid the same
## soft-lock at the top of the Spine, found by a playtester at stage 2:
##
##  - A floor is only standable where nothing stands on it. The road is one
##    slab from 6180 to 13860; the shelf sitting on it cuts it in two, and
##    reach.js treated the halves as one surface — so the far side counted as
##    "the road", which you can always walk back along.
##  - A fall is stepping off an end and landing on the first thing below it,
##    however far down. reach.js ignored any drop over 900 (a crude guard
##    against falling through things), and off the summit's east end it's
##    1,060.
##
## Same conservative numbers as reach.js: a jump everyone can make is 84
## high and 110 across; a fall carries you 190 sideways. Water climbing and
## Wick's double jump aren't modelled — a place only they can leave is
## reported, which is what you want from a trap search.

const JUMP := 84.0
const REACH := 110.0
const FALL := 190.0
const BODY_W := 22.0
const BODY_H := 26.0

var solids: Array = []
var walls: Array = []          # the solids that aren't one-way
var segs: Array = []
var by_y := {}                 # top height → the segments at it


func _init(geom: Array) -> void:
	solids = geom
	for s in geom:
		var free: Array = [[s.x, s.x + s.w]]
		for t in geom:
			if is_same(t, s) or t.oneway:
				continue
			# anything in the body's height above a top covers that part of it
			if t.y < s.y and t.y + t.h > s.y - BODY_H:
				free = _cut(free, t.x, t.x + t.w)
		for f in free:
			if f[1] - f[0] >= BODY_W:
				segs.append({"i": segs.size(), "x0": f[0], "x1": f[1], "y": s.y, "oneway": s.oneway})
	for t in geom:
		if not t.oneway:
			walls.append(t)
	for sg in segs:
		if not by_y.has(sg.y):
			by_y[sg.y] = []
		by_y[sg.y].append(sg)


static func _cut(free: Array, a: float, b: float) -> Array:
	var out: Array = []
	for f in free:
		if b <= f[0] or a >= f[1]:
			out.append(f)
			continue
		if a > f[0]:
			out.append([f[0], a])
		if b < f[1]:
			out.append([b, f[1]])
	return out


## is there a solid where a body standing at height y would be, in column x?
func _wall(x: float, y: float) -> bool:
	for t in walls:
		if x >= t.x and x <= t.x + t.w and t.y < y and t.y + t.h > y - BODY_H:
			return true
	return false


## the segment you land on falling from height y down column x, or null
func _landing(x: float, y: float, skip := -1) -> Variant:
	var best_y := INF
	for t in solids:
		if x < t.x or x > t.x + t.w:
			continue
		if t.y > y and t.y < best_y:
			best_y = t.y
	if best_y == INF:
		return null
	for s in by_y.get(best_y, []):
		if s.i != skip and x >= s.x0 and x <= s.x1:
			return s
	return null          # landed on a sliver too narrow or too low to stand on


## edges are segment indices: Array.has on Dictionaries compares their
## contents, and doing that thousands of times took minutes
func edges_from(a: Dictionary) -> Array:
	var out: Array = []
	# up, or across at the same height: reach.js's rules
	for b in segs:
		if b.i == a.i:
			continue
		var rise: float = a.y - b.y
		var gap := maxf(0.0, maxf(b.x0 - a.x1, a.x0 - b.x1))
		if rise > 0 and rise <= JUMP and gap <= REACH:
			if b.oneway or gap > 0 or not (a.x0 >= b.x0 and a.x1 <= b.x1):
				out.append(b.i)
		elif rise == 0 and gap <= REACH:
			out.append(b.i)
	# down: step off either end and drift up to FALL sideways; the first
	# thing under you is where you land, however far down
	for dir in [-1, 1]:
		var edge: float = a.x1 if dir > 0 else a.x0
		var d := 0.0
		while d <= FALL:
			var cx: float = edge + dir * (d + BODY_W / 2)
			if _wall(cx, a.y):
				break                       # can't get past a wall at your own height
			var b: Variant = _landing(cx, a.y, a.i)
			if b != null and not out.has(b.i):
				out.append(b.i)
			d += 8
	# and down through a one-way
	if a.oneway:
		var x: float = a.x0 + BODY_W / 2
		while x <= a.x1 - BODY_W / 2:
			var b: Variant = _landing(x, a.y + 1, a.i)
			if b != null and not out.has(b.i):
				out.append(b.i)
			x += 16
	return out


## the same seeds as reach.js: the start, the summit, and Firstlight
func seeds() -> Array:
	var out: Array = []
	for s in segs:
		if (s.x0 <= 180 and s.x1 >= 202 and s.y >= 440 and s.y < 480) \
				or (s.y == -600 and s.x0 >= 9500) or (s.y == 230 and s.x0 >= 7100):
			out.append(s)
	return out


## surfaces you can get into from a seed but can't get back to one from
func traps() -> Array:
	var fwd := {}
	var back := {}
	for s in segs:
		fwd[s.i] = edges_from(s)
		back[s.i] = []
	for s in segs:
		for bi in fwd[s.i]:
			back[bi].append(s.i)
	var sd := seeds()
	var seen := _flood(sd, fwd)
	var home := _flood(sd, back)
	return segs.filter(func(s): return seen.has(s.i) and not home.has(s.i))


func _flood(from: Array, adj: Dictionary) -> Dictionary:
	var seen := {}
	var q: Array = []
	for s in from:
		seen[s.i] = true
		q.append(s.i)
	while q.size():
		var a: int = q.pop_front()
		for b in adj[a]:
			if not seen.has(b):
				seen[b] = true
				q.append(b)
	return seen
