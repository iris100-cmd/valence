extends RefCounted
## Static reachability, ported from prototype/tests/reach.js: treat every top
## edge as a standable surface and work out which surfaces can be got to from
## which. It answers the question that matters when geometry changes — is
## anything orphaned, and is there anywhere you can get into and not out of?
## It also answers the harder one: with the shut doors treated as walls, can
## you get from the hall to the record floor WITHOUT opening them?
##
## The constants are deliberately conservative:
const JUMP := 84.0     # Kohl jumps 80, Oxa 86 — anything over 84 is a gate
const REACH := 110.0   # how far you can carry a jump sideways
const FALL := 190.0    # how far you can step off something and still land on it

## The back walls of the Vent and Flue pockets are walls, not ledges — their
## tops are 180px over the pocket floor. reach.js counts them out by name.
const WALL_TOPS := ["3460@-270", "5380@-300"]

const NEW := [
	["THE VENT", [3100, 3510, -INF, 270]],
	["THE FLUE", [4970, 5430, -INF, 310]],
	["the sink hole", [5960, 6360, 470, 840]],
	["THE SUMP", [5500, 6530, 850, 1000]],
	["the deep gallery", [3490, 5570, 1000, 1130]],
	["the false stair", [5140, 5510, 700, 1060]],
	["the pocket", [-INF, INF, 1140, 1400]],
	["the west shaft", [3570, 3800, 480, 1060]],
	["the high road", [5800, 9700, -960, -650]],
]

var surf: Array = []
var doors: Array = []


func _init(geom: Array, shut_doors: Array) -> void:
	for i in geom.size():
		var s: Dictionary = geom[i]
		surf.append({"i": i, "x0": s.x, "x1": s.x + s.w, "y": s.y, "oneway": s.oneway})
	doors = shut_doors


static func hgap(a: Dictionary, b: Dictionary) -> float:
	if a.x1 < b.x0:
		return b.x0 - a.x1
	if b.x1 < a.x0:
		return a.x0 - b.x1
	return 0.0


static func blocked(a: Dictionary, b: Dictionary) -> bool:
	if b.oneway:
		return false
	if hgap(a, b) > 0:
		return false
	return a.x0 >= b.x0 and a.x1 <= b.x1


## a shut door is a wall: you cannot cross its x at any height inside it
func crosses_door(a: Dictionary, b: Dictionary) -> bool:
	for d in doors:
		var dx: float = d.x + d.w / 2
		var spans: bool = (a.x1 <= dx and b.x0 >= dx) or (b.x1 <= dx and a.x0 >= dx)
		if not spans:
			continue
		# the door blocks unless BOTH ends are clear above its body
		if not (a.y < d.y and b.y < d.y):
			return true
	return false


func edge(a: Dictionary, b: Dictionary, with_doors: bool) -> bool:
	if a.i == b.i:
		return false
	if with_doors and crosses_door(a, b):
		return false
	var g := hgap(a, b)
	var rise: float = a.y - b.y
	if rise > 0:
		if rise > JUMP or g > REACH:
			return false
		return not blocked(a, b)
	if -rise > 900:
		return false
	return g <= (REACH if rise == 0 else FALL)


func seeds() -> Array:
	var start: Variant = null
	for s in surf:
		if s.x0 <= 180 and s.x1 >= 202 and s.y >= 440 and s.y < 480 and (start == null or s.y < start.y):
			start = s
	var out: Array = [start]
	for s in surf:
		if (s.y == -600 and s.x0 >= 9500) or (s.y == 230 and s.x0 >= 7100):
			out.append(s)
	return out


func flood(on: Array, from: Array, with_doors: bool) -> Dictionary:
	var seen := {}
	for s in from:
		seen[s.i] = true
	var q := from.duplicate()
	while q.size():
		var a: Dictionary = q.pop_front()
		for b in on:
			if not seen.has(b.i) and edge(a, b, with_doors):
				seen[b.i] = true
				q.append(b)
	return seen


## The whole report reach.js printed, as data.
func run() -> Dictionary:
	var sd := seeds()
	var seen := flood(surf, sd, false)
	# backwards: which surfaces can get back to a seed
	var back := {}
	for s in sd:
		back[s.i] = true
	var q := sd.duplicate()
	while q.size():
		var b2: Dictionary = q.pop_front()
		for a in surf:
			if not back.has(a.i) and edge(a, b2, false):
				back[a.i] = true
				q.append(a)
	var traps := surf.filter(func(s): return seen.has(s.i) and not back.has(s.i))

	var areas := {}
	var checks := NEW.duplicate()
	checks.append(["works: the hall", null])
	checks.append(["works: the top", null])
	for c in checks:
		var name: String = c[0]
		var list := surf.filter(func(s): return _in_area(name, c[1], s) \
			and not WALL_TOPS.has("%d@%d" % [s.x0, s.y]))
		areas[name] = {"surfaces": list.size(), "allReachable": list.all(func(s): return seen.has(s.i))}

	return {"surfaces": surf.size(), "reachable": seen.size(), "traps": traps,
		"areas": areas, "puzzleHolds": _puzzle_holds(),
		"unreachable": surf.filter(func(s): return not seen.has(s.i) and s.y < 1500) \
			.map(func(s): return [s.x0, s.x1, s.y])}


static func _in_area(name: String, box: Variant, s: Dictionary) -> bool:
	if name == "works: the hall":
		return s.y == -1080 or (s.y == -1150 and s.x0 < 9400)
	if name == "works: the top":
		return s.y >= -1650 and s.y <= -1140 and s.x0 >= 6200
	return s.x0 >= box[0] and s.x1 <= box[1] and s.y >= box[2] and s.y <= box[3]


## The hall floor is ONE slab with the shutters standing on it, so a
## surface-level flood walks straight along it through a closed door. To
## model the shutters honestly, cut every surface at every shutter's x first;
## then an edge that crosses one has to be a real jump over it.
func _puzzle_holds() -> bool:
	var cuts: Array = doors.map(func(d): return d.x + d.w / 2)
	var gsurf: Array = []
	for a in surf:
		var xs: Array = [a.x0]
		for c in cuts:
			if c > a.x0 + 1 and c < a.x1 - 1:
				xs.append(c)
		xs.append(a.x1)
		for k in xs.size() - 1:
			gsurf.append({"i": gsurf.size(), "x0": xs[k], "x1": xs[k + 1], "y": a.y, "oneway": a.oneway})
	var in_hall := gsurf.filter(func(s): return s.y == -1080 and s.x1 <= cuts[0] + 1)
	var gated := flood(gsurf, in_hall, true)
	var last_door: float = cuts.max()
	var past_it := gsurf.filter(func(s): return gated.has(s.i) and s.x0 >= last_door and s.y <= -1000)
	return in_hall.size() > 0 and past_it.is_empty()
