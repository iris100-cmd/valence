extends RefCounted
## The port's half of the scenario runner — test_combat.gd and
## test_machinery.gd play their scenarios through this, and the prototype's
## reference/lib/scenarios.js plays the same ops the same way. Every roll is
## pinned, every tick is 1/60s, and each snapshot has the same fields in the
## same shape as the prototype's.

const Story := preload("res://core/sim/story.gd")
const Dev := preload("res://dev/dev.gd")
const Sim := preload("res://core/sim/sim.gd")
const Screen := preload("res://ui/screen.gd")
const Sounds := preload("res://core/sounds.gd")

var dev: Dev
var ticks := 0
var sounds: Array = []      # [tick, "blip", …] — the calls the prototype's synth would have had
var flashes: Array = []     # [tick, alpha]
var _flash_n := 0


## Ticks one at a time, so every sound is put down against the tick it came
## on — the prototype's log counts the same way (reference/lib/proto.js):
## anything an op does between ticks belongs to the tick before.
func tick(n := 1) -> void:
	for i in n:
		listen()
		dev.tick(1)
		ticks += 1
		listen()


## what the sim has said since the last look, as the prototype's synth calls
func listen() -> void:
	var s := dev.sim
	for name in s.sounds:
		var calls := Sounds.calls(name)
		if calls.is_empty():
			calls = [["unknown", name]]          # a name the table hasn't got shows up as itself
		for c in calls:
			sounds.append([ticks] + c.map(r4))
	s.sounds.clear()
	# (two level-ups in one tick are two flashes, at the same brightness)
	var n: int = s.flash.get("n", 0)
	for k in n - _flash_n:
		flashes.append([ticks, r4(s.flash.a)])
	_flash_n = n


static func r4(v: Variant) -> Variant:
	return floorf(v * 1e4 + 0.5) / 1e4 if (v is float or v is int) else v


func key(action: String, down: bool) -> void:
	dev.sim.input.set_action(action, down, down)


static func r2(v: float) -> float:
	return floorf(v * 100 + 0.5) / 100


static func st(o: Dictionary) -> Dictionary:
	var q := {}
	for k in o:
		if o[k] > 0:
			q[k] = floorf(o[k] * 1000 + 0.5) / 1000
	return q


var world := false
var story := false
var editor := false
var screen: Screen = null           # the interface, for 'ui' snapshots


## ticks for a wait the prototype's real-time tests wrote in milliseconds
static func ms(n: float) -> int:
	return int(floorf(n * 60 / 1000 + 0.5))


## the prototype's snapshot, field for field (reference/lib/scenarios.js)
func snap(label: String) -> Dictionary:
	var s := dev.sim
	var p := s.player
	var hps := {}
	var lvls := {}
	for id in s.party:
		hps[id] = r2(s.hp_pool[id])
		lvls[id] = "%d:%d" % [s.lvl_of(id), s.xp_of(id)]
	var b: Variant = null
	if s.boss != null:
		b = {"who": s.boss.who, "hp": r2(s.boss.hp), "state": s.boss.state, "x": r2(s.boss.x), "y": r2(s.boss.y),
			"dead": s.boss.dead}
	listen()
	var snd := sounds
	var fl := flashes
	sounds = []
	flashes = []
	var out := {"label": label, "t": ticks, "sounds": snd, "flashes": fl,
		"player": {"x": r2(p.x), "y": r2(p.y), "vx": r2(p.vx), "vy": r2(p.vy), "hp": r2(p.hp), "maxhp": p.maxhp,
			"face": p.face, "form": p.form, "dead": p.dead > 0, "st": st(p.st), "who": s.party[s.active]},
		"hps": hps, "lvls": lvls, "xp": s.xp_tally, "kills": s.kill_tally, "electrons": s.electrons, "hplus": s.hplus,
		"enemies": s.enemies.map(func(e): return {"kind": e.kind, "x": r2(e.x), "y": r2(e.y), "hp": r2(e.hp),
			"lvl": e.lvl, "st": st(e.get("st", {}))}),
		"boss": b,
		"buffs": {"dmg": s.buffs.dmg, "def": s.buffs.def, "redirect": s.buffs.redirect},
		"zones": s.zones.size(), "bolts": s.bolts.size(), "beams": s.beams.size(),
		"warns": s.warns.filter(func(w): return not w.fired).size(),
		"drops": s.drops.size(), "ions": s.ions.size()}
	if world:
		var near: Variant = null
		if s.near_thing != null:
			near = "%s:%s" % [s.near_thing.kind, s.near_thing.ref.get("id", "")]
		out.world = {"carry": p.carry, "carryT": r2(p.carry_t),
			"coils": s.coils.map(func(c): return [c.charge, r2(c.t)]), "doors": s.doors.map(func(d): return d.open),
			"nodes": s.nodes.map(func(n): return n.lit), "checkpoint": [r2(s.checkpoint.x), r2(s.checkpoint.y)],
			"deposits": s.deposits.map(func(d): return [d.hp, d.gone > 0]),
			"read": s.terminals.filter(func(t): return t.read).map(func(t): return t.id), "explored": s.explored.size(),
			"mapOpen": s.map_open, "dlg": s.dlg_active,
			"line": ("%s:%d" % [s.d_line[0], s.d_chars]) if (s.dlg_active and s.d_line != null) else null,
			"safe": [r2(s.safe_spot.x), r2(s.safe_spot.y)] if s.safe_spot != null else null,
			"near": near, "cuttersOn": s.cutters.filter(func(c): return c.on).size()}
	if story:
		var h: Variant = s.hold
		var g: Variant = s.gacha
		out.story = {"state": s.state, "beat": s.beat,
			"hold": [h.x0, h.x1, h.why, h.armed] if h != null else null,
			"prompt": s.prompt_html if s.prompt_on else null,
			"toast": s.toast_text if s.toast_t > 0 else null,
			"npcs": s.npcs.map(func(n): return [n.id, r2(n.x), n.get("talked", false), n.get("dead", false), n.get("near", false)]),
			"ions": s.ions.map(func(i): return [r2(i.x), r2(i.y), i.got]),
			"nodes": s.nodes.map(func(n): return [n.x, n.y, n.lit]),
			"roster": s.roster.duplicate(), "party": s.party.duplicate(), "stock": s.stock.duplicate(),
			"discovered": s.discovered.keys(), "pulls": s.pull_count, "forced": s.forced_pulls.duplicate(),
			"flags": [s.flare_unlocked, s.bond_unlocked, s.summon_unlocked, s.works_open, s.works_gate, s.gate_closed, s.has_map],
			"menus": [s.summon_open, s.party_menu_open, s.bond_open, s.bond_index, g.phase if g != null else null,
				s.multi_results.map(func(q): return q.sym) if s.multi_results != null else null],
			"bossbar": [s.boss_bar.on, s.boss_bar.who, s.boss_bar.sub, s.boss_bar.lvl],
			"memory": s.memory != null, "read": s.terminals.filter(func(t): return t.read).map(func(t): return t.id),
			"terminals": s.terminals.size(),
			"dlg": s.dlg_active, "line": ("%s:%d" % [s.d_line[0], s.d_chars]) if (s.dlg_active and s.d_line != null) else null,
			"swaps": s.swap_count, "moved": floorf(s.moved_dist + 0.5), "cp": [r2(s.checkpoint.x), r2(s.checkpoint.y)]}
	if editor:
		out.editor = {"editing": s.editing, "brush": s.ed_brush, "grid": s.grid,
			"drag": [s.ed_drag.x0, s.ed_drag.y0] if s.ed_drag != null else null,
			"map": s.user_map.map(func(m): return [m.t, m.x, m.y, m.w, m.h]), "erased": s.erase_keys.keys(),
			"solids": s.all_solids().size(),
			"user": s.user_solids.map(func(u): return [u.x, u.y, u.w, u.h, u.oneway, u.rock, u.works, u.crumble]),
			"hazards": s.hazards.filter(func(h): return not s.erased(h)).size(), "deposits": s.deposits.size(),
			"pos": s.ed_pos, "count": s.Editor.count_text(s), "out": s.ed_out, "stored": s.store.read_map().size(),
			"cam": r2(s.cam), "camY": r2(s.cam_y)}
	return out


## the prototype runner's clean slate, the same: nothing alive, nothing in
## flight — and for a fight, no nodes, deposits or cutters either
static func clean(s, world := false) -> void:
	# the prototype's half stubs ensureWorld and runBeats, and empties the NPCs
	s.ensure_on = false
	s.story_on = false
	s.npcs = []
	Story.clear_hold(s)
	s.enemies = []
	s.respawn_queue = []
	if not world:
		s.nodes = []
		s.deposits = []
		s.cutters = []
	s.warns = []
	s.ions = []
	s.drops = []
	s.boss = null
	s.zones = []
	s.bolts = []
	s.beams = []
	s.waves = []
	s.Combat.clear_buffs(s)


func become(id: String) -> void:
	dev.set_party(["aqua", "wick"] if id == "aqua" else ["aqua", id])
	for k in 20:
		if dev.sim.party[dev.sim.active] == id:
			return
		dev.sim.swap_to(dev.sim.party.find(id))
		tick(20)


func run(sc: Dictionary) -> Array:
	world = sc.get("world", false)
	story = sc.get("story", false)
	editor = sc.get("editor", false)
	dev = Dev.new(null, true)      # faithful: the prototype exactly
	dev.sim.const_random = sc.get("random", 0.5)
	if story and sc.get("start", "") == "sandbox":
		dev.sim.start_sandbox()          # the SANDBOX button, then thirty ticks, as proto.js's sandbox()
		# and the click on it, which the prototype's page also took as a swing
		# (its mousedown reached the game: Aqua lunged 1.58px on the first
		# tick). The port's interface eats the click (main.gd); faithful is this.
		dev.sim.input.set_action("light", false, true)
		dev.tick(30)
	elif story and sc.get("start", "") == "title":
		dev.sim.state = "title"
		if sc.has("files"):
			dev.sim.store.write_all(sc.files)
	elif story:
		# a new game with the story running, as reference/lib/proto.js's newGame
		dev.new_game("REF")
		dev.tick(30)
	else:
		dev.sandbox()
		clean(dev.sim, sc.get("world", false))
	if editor:
		dev.sim.ed_mouse = Vector2.ZERO
	ticks = 0
	dev.sim.sounds.clear()
	_flash_n = dev.sim.flash.get("n", 0)
	var out: Array = []
	var s := dev.sim
	for o in sc.ops:
		match o.op:
			"become": become(o.id)
			"party": dev.set_party(o.ids)
			"lvl": dev.set_lvl(int(o.n))
			"warp": dev.warp(o.x, o.y)
			"face": s.player.face = int(o.d)
			"god": dev.god()
			"mortal": dev.mortal()
			"hurtAll": dev.hurt_all(o.f)
			"electrons": s.electrons = int(o.n)
			"readyHeavy": dev.ready_heavy()
			"spawn":
				var e: Dictionary = (Dev.Foes.make_drifter(s, o.x, o.y) if o.kind == "drifter" else Dev.Foes.make_radical(s, o.x, o.y))
				if o.get("frozen", false):
					e.frozen = true
				if o.has("hp"):
					e.hp = float(o.hp)
					e.maxhp = float(o.hp)
				if o.has("faceAway"):
					e.face = s.player.face if o.faceAway else -s.player.face
				s.enemies.append(e)
			"bossDummy": dev.boss_dummy(o.x, o.y)
			"summonBoss": dev.summon_boss(o.who)
			"aim": s.aim = Vector2(o.x, o.y)
			"press":
				if o.action == "talk":
					press_e()          # E, which in the prototype was "next" as well
				else:
					key(o.action, true)
					tick(int(o.get("hold", 1)))
					key(o.action, false)
			"tick": tick(int(o.n))
			"snap": out.append(snap(o.label))
			"dps": out.append(_dps(o.secs))
			"bot": out.append_array(_bot(o.secs, int(o.get("every", 0))))
			# ── the world's machinery ──
			"interact":
				# E — which the prototype also reads as "swap to the next one"
				# (Tab, Q or E), so both actions, as the key does in the game
				for a in ["talk", "swap_next"]:
					key(a, true)
				tick(1)
				for a in ["talk", "swap_next"]:
					key(a, false)
			"advance":
				key("confirm", true)
				tick(1)
				key("confirm", false)
			"shutDoors":
				for d in s.doors:
					d.open = false
					d.flash = 0.0
				s.Machinery.reset_charge(s)
			"die":
				for id in s.roster:
					s.hp_pool[id] = 0.0
				s.player.hp = 0.0
				s.player.maxhp = s.CHARS[s.char_now().id].maxhp
				s.player.dead = 1.2
			"hold": key(o.action, true)
			"release": key(o.action, false)
			"roadbot": out.append_array(_roadbot(o))
			# ── the story ──
			"skipTo": dev.skip_to(int(o.n))
			"closeDlg": dev.close_dlg()
			"unhold": dev.unhold()
			"clear": dev.clear()
			"swap": dev.swap(int(o.i))
			"giveE": dev.give_e(int(o.n))
			"giveIons": s.hplus += int(o.n)
			"takeIons": dev.take_ions()
			"moved": dev.moved(o.n)
			"readAll": dev.read_all()
			"useTap": dev.tap()
			"useCoil": dev.coil(o.id)
			"unlock":
				s.flare_unlocked = true
				s.bond_unlocked = true
			"stockAdd":
				for k in o.add:
					s.stock[k] = int(s.stock.get(k, 0)) + int(o.add[k])
				s.Gacha.check_discoveries(s)
			"pull": dev.pull(int(o.n))
			"openSummon":
				s.summon_unlocked = true
				s.Gacha.toggle_summon(s, true)
			"addParty":
				for id in o.ids:
					if not s.roster.has(id):
						s.roster.append(id)
						s.hp_pool[id] = s.max_hp_of(id)
						if s.party.size() < s.MAX_PARTY:
							s.party.append(id)
			"bondNav": s.Gacha.nav_bond(s, int(o.d))
			"partyToggle": s.Gacha.party_toggle(s, o.id)
			"partyRemove": s.Gacha.party_remove(s, o.id)
			"partyMove": s.Gacha.party_move(s, int(o.i), int(o.d))
			"save":
				s.save_game()
				var f: Dictionary = s.store.read_all()[s.profile]
				f.erase("ts")
				out.append({"label": o.get("label", "save"), "file": f})
			"load":
				s.load_game(o.get("name", "REF"))
				s.start_game(true)
			"storybot": out.append_array(_storybot())
			# ── the map editor ──
			"editor": s.Editor.toggle(s, o.get("on"))
			"mouse": s.ed_mouse = Vector2(o.x, o.y)
			"mouseWorld": s.ed_mouse = Vector2(o.x - s.cam, o.y - s.cam_y)
			"edCopy": s.Editor.copy_map(s)
			"edClear": s.Editor.clear_edits(s)
			"ui": out.append({"label": o.label, "t": ticks, "ui": ui_layout()})
	if screen != null:
		screen.free()
		screen = null
	return out


## the interface laid out in this state, the CSS transitions run to rest — as
## the prototype's runner waits 1.3s before it reads the page
func ui_layout() -> Dictionary:
	if screen == null:
		screen = Screen.new()
		screen.attach(dev.sim)
	screen.paint(0.0)
	screen.paint(1.3)
	var out := {}
	for k in screen.css.boxes:
		var b: Dictionary = screen.css.boxes[k]
		out[k] = {"x": b.x, "y": b.y, "w": b.w, "h": b.h, "op": b.op, "text": b.text, "color": b.color, "font": b.font}
	return out


## E: in the prototype it is "use" AND "next character" (the parity runs are
## faithful, so they press both, as the key did)
func press_e() -> void:
	for a in ["talk", "swap_next"]:
		key(a, true)
	tick(1)
	for a in ["talk", "swap_next"]:
		key(a, false)


func press(a: String) -> void:
	if a == "talk":
		press_e()
		return
	key(a, true)
	tick(1)
	key(a, false)


func wait(n: float) -> void:
	tick(ms(n))


## poll every 120ms, as the prototype's tests did, up to `limit` ms
func until(cond: Callable, limit: float) -> bool:
	var t := 0.0
	while t < limit:
		if cond.call():
			return true
		wait(120)
		t += 120
	return false


func clear_dlg() -> void:
	wait(300)
	for i in 180:
		if not dev.sim.dlg_active:
			return
		dev.close_dlg()
		wait(90)


## prototype/tests/town.js, the playthrough bot — reference/lib/scenarios.js's
## storybot, the same decisions on the same ticks
func _storybot() -> Array:
	var shots: Array = []
	var s := dev.sim
	var reveal := func(): return s.gacha != null and s.gacha.phase == "reveal"
	var click := func():
		key("light", true)
		tick(1)
		key("light", false)
	var do_pulls := func(n: int):
		press("summon")
		wait(600)
		for i in n:
			if s.hplus < 1:
				break
			dev.pull(1)
			if not until(reveal, 12000):
				break
			wait(500)
			click.call()
			wait(700)
		if s.summon_open:
			press("summon")
			wait(400)
	var bond := func():
		dev.give_e(30)
		wait(200)
		press("bond")
		wait(420)
		press("confirm")
		wait(600)
	var be_who := func(who: String) -> bool:
		for k in 12:
			if s.dlg_active:
				dev.close_dlg()
			if s.party[s.active] == who:
				return true
			var i: int = s.party.find(who)
			if i < 0:
				return false
			dev.swap(i)
			wait(240)
		return false
	var solve_door := func(c: String, who: String):
		be_who.call(who)
		dev.tap()
		wait(260)
		dev.coil(c)
		wait(460)
	var en := func(): return s.enemies.size() > 0

	dev.god()
	var seen := {}
	var result := "GAVE UP"
	for g in 460:
		if s.state == "end":
			result = "REACHED END"
			break
		if s.gacha != null:
			until(reveal, 14000)
			wait(500)
			click.call()
			wait(700)
			continue
		if s.dlg_active:
			clear_dlg()
			continue
		var b: int = s.beat
		var had_en: bool = en.call()
		if not seen.has(b):
			seen[b] = true
			shots.append(snap("beat %d" % b))
		match b:
			1:
				dev.moved(999)
				wait(220)
			2:
				dev.warp(1200)
				wait(420)
			3, 6:
				if had_en:
					dev.clear()
					wait(1200)
			5:
				dev.warp(2530)
				wait(500)
			8:
				dev.take_ions()
				wait(400)
			9:
				do_pulls.call(2)
			11:
				dev.swap(2)
				wait(350)
				if had_en:
					dev.clear()
					wait(1200)
			12:
				dev.warp(3900)
				wait(600)
				clear_dlg()
				dev.warp(4110)
				wait(600)
			13:
				bond.call()
			14:
				until(func(): return s.player.form == "H", 26000)
			15:
				dev.warp(4780)
				wait(700)
			16:
				dev.clear()
				wait(2400)
			17:
				dev.take_ions()
				wait(400)
				do_pulls.call(2)
			18:
				press("party")
				wait(800)
			19:
				if s.party_menu_open:
					press("party")
					wait(400)
				dev.warp(5800)
				wait(700)
			20:
				dev.warp(6270)
				wait(700)
			21:
				if had_en:
					dev.clear()
					wait(1200)
				dev.warp(7040)
				wait(600)
			22:
				bond.call()
			23:
				dev.warp(7035)
				wait(250)
				key("right", true)
				wait(380)
				key("jump", true)
				wait(300)
				key("jump", false)
				until(func(): return s.beat >= 24, 9000)
				wait(500)
				key("right", false)
			24:
				if had_en:
					dev.clear()
					wait(1300)
				dev.warp(7580)
				wait(600)
			25:
				if not seen.has("town"):
					seen["town"] = true
					dev.warp(7700)
					wait(1400)
					continue
				for tx in [7760, 8080, 8400]:
					dev.warp(tx - 40)
					wait(800)
					press("talk")
					wait(500)
					if s.dlg_active:
						clear_dlg()
				dev.warp(8500)
				wait(700)
			28:
				dev.warp(8800)
				wait(700)
			29:
				dev.warp(9600, -626)
				wait(1200)
			31:
				dev.warp(6300, -1106)
				wait(900)
			34:
				dev.warp(6400, -1106)
				wait(800)
			35:
				solve_door.call("c1", "oxa")
			36:
				solve_door.call("c2", "aqua")
			37:
				dev.warp(7920, -1106)
				wait(800)
			38:
				dev.god()
				dev.clear()
				wait(2200)
			40:
				solve_door.call("c3", "oxa")
				solve_door.call("c4", "wick")
			41:
				dev.warp(8840, -1106)
				wait(600)
				dev.read_all()
				wait(500)
			43:
				dev.warp(9680, -1106)
				wait(1300)
			_:
				wait(350)
	var end := snap("end")
	end.result = result
	shots.append(end)
	return shots


## reference/combat.js's damage bench, the same loop
func _dps(secs: float) -> Dictionary:
	dev.god()
	dev.clear()
	dev.drop_boss()
	dev.zap()
	dev.boss_dummy(4700, 398)
	dev.warp(4668, 420)
	dev.face_right()
	var h0: float = dev.sim.boss.hp
	var heavies := 0
	for i in int(secs * 60):
		dev.sim.aim = Vector2(4731, 429)
		var ready := dev.heavy_ready()
		if ready:
			heavies += 1
		var a := "heavy" if ready else "light"
		key(a, true)
		tick(1)
		key(a, false)
		dev.face_right()
		dev.god()
		dev.warp(4668, 420)
	tick(54)
	var h1: float = dev.sim.boss.hp
	return {"label": "dps", "damage": h0 - h1, "heavies": heavies, "dps": floorf((h0 - h1) / (secs + 0.9) * 100 + 0.5) / 100}


## reference/combat.js's fight bot, the same decisions on the same ticks
func _bot(secs: float, every: int) -> Array:
	var out: Array = []
	var s := dev.sim
	var result := "TIMED OUT"
	var held := {"left": false, "right": false}
	for t in int(secs * 60):
		var b: Variant = s.boss
		if b == null or b.dead:
			result = "WON"
			break
		if s.player.dead > 0:
			result = "DIED"
			break
		if t % 6 == 0:
			var gap: float = (b.x + b.w / 2) - (s.player.x + 11)
			var windup: bool = b.state != "idle" or s.warns.filter(func(w): return not w.fired).size() > 0
			var want: Variant = "keep"
			var press := ""
			if windup:
				if absf(gap) < 340:
					want = "left" if gap > 0 else "right"
					if s.player.grounded:
						press = "jump"
				else:
					want = null
			elif absf(gap) > 92:
				want = "right" if gap > 0 else "left"
			elif absf(gap) < 64:
				want = "left" if gap > 0 else "right"
			else:
				want = null
				press = "heavy" if (s.player.cd <= 0 and s.player.atk <= 0) else "light"
			if typeof(want) != TYPE_STRING or want != "keep":
				for k in ["left", "right"]:
					var on: bool = want == k
					if held[k] != on:
						held[k] = on
						key(k, on)
			if press != "":
				key(press, true)
		tick(1)
		for a in ["jump", "light", "heavy"]:
			dev.sim.input.set_action(a, false, false)
		if every and (t + 1) % every == 0:
			out.append(snap("t%d" % (t + 1)))
	for k in ["left", "right"]:
		key(k, false)
	var end := snap("end")
	end.result = result
	out.append(end)
	return out


## the first place two snapshots differ, as a path, or ""
static func diff(got: Variant, want: Variant, path := "") -> String:
	if (got is float or got is int) and (want is float or want is int):
		return "" if absf(float(got) - float(want)) < 1e-6 else "%s: got %s, want %s" % [path, got, want]
	if got is Dictionary and want is Dictionary:
		for k in want:
			if not got.has(k):
				return "%s.%s: missing" % [path, k]
			var d := diff(got[k], want[k], "%s.%s" % [path, k])
			if d != "":
				return d
		for k in got:
			if not want.has(k):
				return "%s.%s: extra (%s)" % [path, k, got[k]]
		return ""
	if got is Array and want is Array:
		if got.size() != want.size():
			return "%s: %d entries, want %d — got %s" % [path, got.size(), want.size(), JSON.stringify(got).left(240)]
		for i in want.size():
			var d := diff(got[i], want[i], "%s[%d]" % [path, i])
			if d != "":
				return d
		return ""
	if got == null and want == null:
		return ""
	return "" if got == want else "%s: got %s, want %s" % [path, got, want]


## reference/lib/scenarios.js's High Road bot, the same: walk east, and wait
## while a beam that crosses the walkway just ahead is lit or humming
func _roadbot(o: Dictionary) -> Array:
	var out: Array = []
	var s := dev.sim
	var result := "TIMED OUT"
	var walking := false
	var look: float = o.get("look", 60)
	for t in int(o.secs * 60):
		var px: float = s.player.x + 11
		if px >= o.goal:
			result = "ARRIVED"
			break
		var danger: bool = s.cutters.any(func(c): return (c.on or c.warn) and c.cx > px - 14 and c.cx < px + look)
		var want: bool = true if o.get("blind", false) else not danger
		if want != walking:
			walking = want
			key("right", want)
		tick(1)
		if o.get("every", 0) and (t + 1) % int(o.every) == 0:
			out.append(snap("t%d" % (t + 1)))
	if walking:
		key("right", false)
	var end := snap("end")
	end.result = result
	out.append(end)
	return out

