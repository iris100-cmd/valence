extends RefCounted
## Save files: the prototype's saveGame, loadGame, readSaves and chapterFor.
##
## A file is the prototype's own shape, field for field (v 1) — the same keys,
## the same values — so a port file and a prototype file can be compared
## directly, and tests/test_saves.gd does. Where the files live is a `store`:
## memory for tests, a JSON file in user:// for the game (FileStore). The
## prototype kept them in localStorage under valence.saves.v1, keyed by the
## name you gave the file.

const Story := preload("res://core/sim/story.gd")


## files in memory — what a test gets
class MemoryStore:
	extends RefCounted
	var all := {}
	var map: Array = []

	func read_all() -> Dictionary:
		return all.duplicate(true)

	func write_all(o: Dictionary) -> bool:
		all = o.duplicate(true)
		return true

	## the map editor's pieces, which the prototype kept apart from the files
	## (valence.usermap.v1): a map you drew is the same in every file
	func read_map() -> Array:
		return map.duplicate(true)

	func write_map(a: Array) -> bool:
		map = a.duplicate(true)
		return true


## files on disk, in one JSON file — what the game gets
class FileStore:
	extends RefCounted
	var path := "user://saves.json"
	var map_path := "user://usermap.json"

	func _init(p := "user://saves.json", m := "user://usermap.json") -> void:
		path = p
		map_path = m

	func read_all() -> Dictionary:
		if not FileAccess.file_exists(path):
			return {}
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		return parsed if parsed is Dictionary else {}

	func write_all(o: Dictionary) -> bool:
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f == null:
			return false
		f.store_string(JSON.stringify(o, " "))
		return true

	func read_map() -> Array:
		if not FileAccess.file_exists(map_path):
			return []
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(map_path))
		return parsed if parsed is Array else []

	func write_map(a: Array) -> bool:
		var f := FileAccess.open(map_path, FileAccess.WRITE)
		if f == null:
			return false
		f.store_string(JSON.stringify(a))
		return true


static func chapter_for(s, b: int) -> String:
	var out: String = s.CHAPTERS[0][1]
	for ch in s.CHAPTERS:
		if b >= ch[0]:
			out = ch[1]
	return out


static func save_game(s) -> bool:
	if s.profile == "":
		return false
	var all: Dictionary = s.store.read_all()
	all[s.profile] = to_file(s)
	return s.store.write_all(all)


## what a file holds — the prototype's saveGame, key for key
static func to_file(s) -> Dictionary:
	return {
		"v": 1, "beat": s.beat, "roster": s.roster.duplicate(), "party": s.party.duplicate(), "active": s.active,
		"hpPool": s.hp_pool.duplicate(), "stock": s.stock.duplicate(),
		"xp": s.xp_pool.duplicate(), "lvl": s.lvl_pool.duplicate(),
		"electrons": s.electrons, "hplus": s.hplus, "swapCount": s.swap_count, "pullCount": s.pull_count,
		"forcedPulls": s.forced_pulls.duplicate(),
		"discovered": s.discovered.keys(),
		"talked": s.talked_npcs.keys(),
		"broken": s.breakables.filter(func(b): return b.broken).map(func(b): return b.id),
		"doors": s.doors.filter(func(d): return d.open).map(func(d): return d.id),
		"logs": s.read_logs.keys(),
		"map": s.has_map, "seen": s.explored.keys(),
		"cp": {"x": s.checkpoint.x, "y": s.checkpoint.y},
		"nodes": s.nodes.map(func(n): return {"x": n.x, "y": n.y, "lit": n.lit}),
		"flare": s.flare_unlocked, "bond": s.bond_unlocked, "summon": s.summon_unlocked,
		"ts": int(Time.get_unix_time_from_system() * 1000),
	}


static func _int(v: Variant) -> int:
	# JavaScript's `x | 0`: a missing or non-number value is 0
	return int(v) if (v is float or v is int) else 0


static func load_game(s, name: String) -> bool:
	var all: Dictionary = s.store.read_all()
	if not all.has(name):
		return false
	var f: Dictionary = all[name]
	s.profile = name
	s.roster = f.roster.duplicate()
	s.party = f.party.duplicate()
	s.active = clampi(_int(f.get("active")), 0, s.party.size() - 1)
	var lv: Dictionary = f.get("lvl", {})
	var xp: Dictionary = f.get("xp", {})
	var hp: Dictionary = f.get("hpPool", {})
	for id in s.CHARS:
		s.lvl_pool[id] = int(lv.get(id, 0)) if lv.get(id, 0) else 1
		s.xp_pool[id] = int(xp.get(id, 0)) if xp.get(id, 0) else 0
	for id in s.CHARS:
		s.hp_pool[id] = float(hp[id]) if hp.get(id) != null else s.max_hp_of(id)
	s.stock = {}
	# old files could carry keys that are not elements at all; one of those
	# would take the whole party panel down with it, so they do not come back
	var st: Dictionary = f.get("stock", {})
	for k in st:
		if s.ELEMENTS.has(k) and st[k] > 0:
			s.stock[k] = int(st[k])
	s.electrons = _int(f.get("electrons"))
	s.hplus = _int(f.get("hplus"))
	s.swap_count = _int(f.get("swapCount"))
	s.pull_count = _int(f.get("pullCount"))
	s.forced_pulls = f.get("forcedPulls", []).duplicate()
	s.discovered = {}
	for k in f.get("discovered", []):
		s.discovered[k] = true
	s.talked_npcs = {}
	for k in f.get("talked", []):
		s.talked_npcs[k] = true
	var broken: Array = f.get("broken", [])
	for b in s.breakables:
		b.broken = broken.has(b.id)
	var opened: Array = f.get("doors", [])
	for d in s.doors:
		d.open = opened.has(d.id)
	# a sandbox file is a workbench, not a run: whatever is in the file, the
	# shutters come up and the loose atoms are restocked, so an old one saved
	# before this was true cannot strand you in the hall
	if name == "SANDBOX":
		for d in s.doors:
			d.open = true
		for sy in s.ELEMENTS:
			s.stock[sy] = maxi(int(s.stock.get(sy, 0)), 4)
	s.read_logs = {}
	for k in f.get("logs", []):
		s.read_logs[k] = true
	s.has_map = bool(f.get("map", false))
	s.explored = {}
	for k in f.get("seen", []):
		s.explored[k] = true
	s.terminals = []
	s.works_open = false
	s.works_gate = false
	s.memory = null
	s.mem_pending = false
	s.flare_unlocked = bool(f.get("flare", false))
	s.bond_unlocked = bool(f.get("bond", false))
	s.summon_unlocked = bool(f.get("summon", false))

	s.nodes = f.get("nodes", []).map(func(n): return {"x": float(n.x), "y": float(n.y), "lit": n.lit, "cool": 2.0,
		"label": "", "ph": s.rnd(0, 6.3)})
	s.enemies = []
	s.ions = []
	s.npcs = []
	s.drops = []
	s.waves = []
	s.boss = null
	s.respawn_queue = []
	s.gate_closed = false
	Story.clear_hold(s)
	s.safe_spot = null
	s.reset_crumbles()
	s.Machinery.reset_charge(s)
	s.map_open = false
	s.warns = []
	s.bolts = []
	s.zones = []
	s.beams = []
	s.Combat.clear_buffs(s)
	s.Machinery.refill_deposits(s)
	s.boss_bar.on = false

	s.checkpoint = {"x": float(f.cp.x), "y": float(f.cp.y)}
	var p = s.player
	p.x = s.checkpoint.x
	p.y = s.checkpoint.y
	p.vx = 0.0
	p.vy = 0.0
	p.form = "H"
	p.form_t = 0.0
	p.iframe = 1.0
	p.dead = 0.0
	s.sync_active()
	s.cam = clampf(p.x - s.W / 2, 0, s.WORLD_W - s.W)
	s.cam_y = 0.0

	# fast-forward the script: mark everything before as done, re-enter the current beat
	s.beat = clampi(_int(f.get("beat")), 0, Story.COUNT - 1)
	for i in Story.COUNT:
		s.beat_started[i] = i < s.beat
	s.loading = true
	s.beat_entered = false
	s.beat_t = 0.0
	s.beat_started[s.beat] = true
	Story._call("enter_%d" % s.beat, [s])
	Story.ensure_world(s)            # anything an EARLIER beat put in the world
	s.loading = false
	return true


static func delete_save(s, name: String) -> void:
	var all: Dictionary = s.store.read_all()
	all.erase(name)
	s.store.write_all(all)


## the files, newest first, as the title card lists them
static func profiles(s) -> Array:
	var all: Dictionary = s.store.read_all()
	var names: Array = all.keys()
	names.sort_custom(func(a, b): return float(all[a].get("ts", 0)) > float(all[b].get("ts", 0)))
	return names.map(func(n): return {"name": n, "file": all[n], "chapter": chapter_for(s, _int(all[n].get("beat"))),
		"named": all[n].get("roster", []).size()})
