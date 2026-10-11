extends Node2D
## The running game: owns the simulation, feeds it this tick's input, and
## draws what it left behind. Stage 1 starts the way the prototype's SANDBOX
## did — everyone at level 8, every shutter up, on the works floor — with a
## few dev keys to get around a world that has no story in it yet.
##
## The drawing order is the prototype's step(), with the same transforms:
## translate(shake), background, translate(0, -camY), the world, restore,
## vignette. Enemies, NPCs and the rest join in the stages that port them.

const Sim := preload("res://core/sim/sim.gd")
const Dev := preload("res://dev/dev.gd")
const Controls := preload("res://core/controls.gd")
const Canvas2D := preload("res://render/canvas2d.gd")
const View := preload("res://render/view.gd")
const Frame := preload("res://render/frame.gd")
const Hud := preload("res://ui/hud.gd")

var sim: Sim
var dev: Dev
var canvas: Canvas2D
var view: View
var hud: Hud

var lineup := 0          # dev: which four of the ten are fielded
var god_mode := false    # dev: nothing lands
var place := -1          # dev: the last place T took you
var places: Array = []


func _ready() -> void:
	Controls.install()
	sim = Sim.new()
	dev = Dev.new(sim)
	sim.setup_sandbox()
	canvas = Canvas2D.new(self)
	view = View.new(canvas, sim)
	places = dev.landmarks().filter(func(m): return not is_nan(m.x))
	hud = Hud.new()
	add_child(hud)
	hud.help_lines = HELP
	get_tree().root.size_changed.connect(_fit)
	_fit()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots(a.substr(8))
		elif a == "--bench":
			_bench()


# ── how long a frame costs ────────────────────────────────────────────────
# `godot --path game -- --bench` walks right through every named place for
# 1.5 seconds each and prints what the simulation and the drawing cost per
# frame. Drawing is GDScript building canvas commands every frame, and a
# phone is several times slower than a laptop, so this is the number to watch.

func _bench() -> void:
	set_physics_process(false)
	hud.visible = false
	var worst := {"draw": 0.0, "step": 0.0}
	print("place                draw ms   step ms")
	for m in places:
		sim.state = "play"
		sim.parts = []
		dev.warp(m.x, m.y)
		sim.cam = clampf(m.x + 11 - sim.W / 2, 0, sim.WORLD_W - sim.W)
		sim.cam_y = clampf(m.y - 300, sim.CAM_TOP, sim.CAM_BOT)
		var draw_total := 0
		var step_total := 0
		var n := 90
		layer_us.clear()
		_draws = 0
		for i in n:
			sim.input.set_action("right", true, false)
			var t0 := Time.get_ticks_usec()
			sim.step(Dev.DT)
			step_total += Time.get_ticks_usec() - t0
			queue_redraw()
			await RenderingServer.frame_post_draw
			draw_total += _draw_us
		var d := draw_total / 1000.0 / n
		var st := step_total / 1000.0 / n
		worst.draw = maxf(worst.draw, d)
		worst.step = maxf(worst.step, st)
		var layers: Array = []
		for k in layer_us:
			if layer_us[k] / 1000.0 / n >= 0.5:
				layers.append("%s %.1f" % [k, layer_us[k] / 1000.0 / n])
		layer_us.clear()
		print("%-20s %7.2f   %7.3f   %s   (%d draws / %d frames)" % [m.name.substr(0, 20), d, st, ", ".join(layers), _draws, n])
	print("worst                %7.2f   %7.3f" % [worst.draw, worst.step])
	get_tree().quit()


# ── screenshots for tools/shots.js ───────────────────────────────────────
# `godot --path game -- --shots=spec.json` poses the game at each spot in the
# spec exactly as tools/shots.js poses the prototype, draws one frame, saves
# it, and quits. The HUD is hidden: the prototype's HUD is HTML, not canvas.

func _shots(spec_path: String) -> void:
	set_physics_process(false)
	hud.visible = false
	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(spec_path))
	# faithful: photographed against the prototype, so its bugs are drawn too —
	# unless the spec asks for the game as shipped
	sim = Sim.new(spec.get("faithful", true))
	sim.setup_sandbox()
	dev = Dev.new(sim)
	view = View.new(canvas, sim)
	var width := int(spec.get("width", 960))
	if width != 960:
		# anything the drawing doesn't cover shows up magenta
		RenderingServer.set_default_clear_color(Color.MAGENTA)
		get_window().size = Vector2i(width * 2, 1080)
		await get_tree().process_frame
		_fit()
	for s in spec.spots:
		pose(sim, s)
		sim.step(Dev.DT)
		queue_redraw()
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var want := Vector2i(int(sim.W), 540)
		if img.get_size() != want:
			img.resize(want.x, want.y, Image.INTERPOLATE_BILINEAR)
		img.save_png(spec.out.path_join(s.name + (".godot.png" if width == 960 else ".wide%d.png" % width)))
	get_tree().quit()


## the same pose tools/shots.js gives the prototype: the camera snaps to the
## player (state "title" does that), nothing in flight, the clock at s.time
static func pose(sm: Sim, s: Dictionary) -> void:
	sm.state = "title"
	sm.set_party([s.who])
	sm.active = 0
	sm.sync_active()
	var p := sm.player
	p.form = s.form
	p.form_t = 22.0 if s.form != "H" else 0.0
	p.x = s.x
	p.y = s.y
	p.vx = 0.0
	p.vy = 0.0
	p.face = int(s.face)
	p.phase = s.phase
	p.wobble = 0.0
	p.sq = 1.0
	p.trail = []
	p.iframe = 0.0
	p.swap_fx = 0.0
	p.climbing = 0
	p.grounded = true
	sm.parts = []
	sm.cam = 0.0
	sm.cam_y = s.camY
	sm.time = s.time - Dev.DT
	sm.shake = 0.0
	sm.shake_t = 0.0
	p.carry = 0
	sm.near_thing = null
	sm.map_open = s.get("map", false)
	sm.memory = s.memory.duplicate() if s.get("memory") is Dictionary else null
	# fights: the same things tools/shots.js builds on the prototype, field for field
	sm.enemies = []
	sm.boss = null
	for k in ["bolts", "beams", "zones", "waves", "warns", "drops", "ions"]:
		sm.set(k, [])
	sm.hold = null
	sm.gacha = null
	for n in sm.npcs:
		n.ph = 1.3
		n.near = false
	for o in s.get("setup", []):
		var f: Dictionary = o.duplicate()
		var k: String = f.e
		f.erase("e")
		match k:
			"radical", "drifter":
				var e: Dictionary = sm.Foes.make_radical(sm, f.x, f.y) if k == "radical" else sm.Foes.make_drifter(sm, f.x, f.y)
				e.merge(f, true)
				sm.enemies.append(e)
			"boss":
				var b: Dictionary = sm.Foes.make_brine(sm, f.x, f.y) if f.who == "brine" else sm.Foes.make_boss(sm, f.x, f.y)
				b.merge(f, true)
				sm.boss = b
			"zone": sm.Combat.add_zone(sm, f)
			"bolt":
				sm.Combat.spawn_bolt(sm, f.x, f.y, signf(f.vx), 2, f.col, {"r": f.r})
				sm.bolts[sm.bolts.size() - 1].merge(f, true)
			"beam": sm.beams.append({"t": 0.0}.merged(f, true))
			"warn": sm.warns.append({"dmg": 10.0, "steal": 0, "fired": 0.0}.merged(f, true))
			"wave": sm.waves.append({"spd": 620.0, "dmg": 5.0, "hit": []}.merged(f, true))
			"drop": sm.drops.append({"vx": 0.0, "vy": 0.0, "got": false}.merged(f, true))
			"ion": sm.ions.append({"got": false}.merged(f, true))
			"npc":
				sm.Story.add_npc(sm, f)
				sm.npcs[sm.npcs.size() - 1].ph = 1.3
				sm.npcs[sm.npcs.size() - 1].merge(f, true)
			"hold":
				sm.hold = {"why": "", "bump": 0.0, "side": 1, "nag": 0.0, "armed": true, "baseY": null}.merged(f, true)
			"gacha":
				# the electrons' paths are written into the spec: each game rolls its own
				var pl: Dictionary = sm.Gacha.pull_of_char(sm, f.charId) if f.has("charId") else sm.Gacha.pull_of_element(sm, f.sym)
				sm.Gacha.start_gacha(sm, pl, null)
				var g: Dictionary = sm.gacha
				for i in g.es.size():
					var e: Dictionary = g.es[i]
					e.a0 = i * 0.7
					e.r0 = 420.0 + (i * 53) % 280
					e.delay = 0.1 + float(i) / g.shown * 0.9 + 0.025
					e.spin = 2.6 * (1 if i % 2 else -1)
				g.t = f.t
				g.phase = f.phase
				g.settled = int(f.get("settled", 0))


func _physics_process(delta: float) -> void:
	for a in Controls.SIM_ACTIONS:
		sim.input.set_action(a, Input.is_action_pressed(a), Input.is_action_just_pressed(a))
	# a Mac trackpad has one button: ctrl+click is the right click
	var ctrl := Input.is_key_pressed(KEY_CTRL)
	var click_held := Input.is_action_pressed("light")
	var click_now := Input.is_action_just_pressed("light")
	sim.input.set_action("light", click_held and not ctrl, click_now and not ctrl)
	sim.input.set_action("heavy", Input.is_action_pressed("heavy") or (click_held and ctrl),
		Input.is_action_just_pressed("heavy") or (click_now and ctrl))
	sim.aim = _aim()
	_dev_keys()
	var shown_t := sim.toast_t
	sim.step(delta)
	if sim.toast_t > shown_t:
		hud.toast(sim.toast_text)       # interim: the stage-4 HUD reads sim.toast_* itself
	sim.sounds.clear()      # sound is stage 4
	sim.hud_events.clear()


func _process(delta: float) -> void:
	queue_redraw()
	hud.show_area(sim.area_now)
	hud.status = _status()


var _draw_us := 0
var _draws := 0


func _draw() -> void:
	_draws += 1
	var t0 := Time.get_ticks_usec()
	_paint()
	_draw_us = Time.get_ticks_usec() - t0


## per-layer cost, filled only while benchmarking
var layer_us := {}


func _paint() -> void:
	Frame.paint(view, sim.shake_offset(), _layer)


func _layer(name: String, fn: Callable) -> void:
	var t0 := Time.get_ticks_usec()
	fn.call(view)
	layer_us[name] = layer_us.get(name, 0) + Time.get_ticks_usec() - t0


## where the player is aiming, in world coordinates: the mouse — or, with a
## controller, the right stick, which wins whenever it's pushed. Only Vesper's
## basic attack reads it (milestone 2 decides how a phone aims).
func _aim() -> Vector2:
	var stick := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var rs := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if rs.length() > 0.35:
		return Vector2(sim.player.x + 11, sim.player.y + 13) + rs.normalized() * 300
	var m := get_local_mouse_position()
	return Vector2(m.x + sim.cam, m.y + sim.cam_y)


# ── wider screens ─────────────────────────────────────────────────────────
# Decided at stage 1: a screen wider than 16:9 sees more of the world to
# either side, at the same height — up to 20:9, the widest common phone
# (1200 wide). Past that, and on anything squarer than 16:9, the extra
# becomes bars. Height never changes: the camera's bands, the motes and
# everything else vertical were written for 540, and stay exactly that.

const MAX_ASPECT := 20.0 / 9.0


static func view_size_for(win: Vector2) -> Vector2i:
	var a := win.x / maxf(win.y, 1.0)
	if a <= 16.0 / 9.0 + 1e-6:
		return Vector2i(960, 540)
	return Vector2i(int(round(540.0 * minf(a, MAX_ASPECT))), 540)


func _fit() -> void:
	var size := view_size_for(Vector2(get_window().size))
	get_tree().root.content_scale_size = size
	sim.W = size.x
	sim.H = size.y


# ── stage 1 dev keys ─────────────────────────────────────────────────────

const HELP := [
	"A D / arrows  move        SPACE W  jump (hold for height)        S + SPACE  drop through a grating",
	"CLICK J Z  attack        RIGHT-CLICK K X  heavy (ctrl+click on a trackpad)        1-4  swap   TAB Q  next",
	"[ ]  change who's in the party        B  bond        P  party        G  summon        T  next place   SHIFT+T  previous",
	"R  radical   F  drifter   O  fight the Oxidizer   I  fight Brine   C  clear   = -  party level   V  invincible",
	"E  use / read        N  map        Y  the memory (its story trigger is stage 4)        H  hide this",
]


func _dev_keys() -> void:
	if Input.is_action_just_pressed("dev_help"):
		hud.help_on = not hud.help_on
	var step := 0
	if Input.is_action_just_pressed("dev_lineup_next"):
		step = 1
	elif Input.is_action_just_pressed("dev_lineup_prev"):
		step = -1
	if step != 0 and sim.player.form == "H":
		# four at a time, wrapping through all ten
		var ids: Array = sim.roster
		lineup = (lineup + step * 4 + ids.size() * 4) % ids.size()
		var four: Array = []
		for i in 4:
			four.append(ids[(lineup + i) % ids.size()])
		sim.set_party(four)
		sim.active = 0
		sim.sync_active()
		sim.toast("party: " + " · ".join(four.map(func(id): return sim.CHARS[id].name)))
	# stage 2: something to fight
	var p := sim.player
	if Input.is_action_just_pressed("dev_radical") or Input.is_action_just_pressed("dev_drifter"):
		var kind := "radical" if Input.is_action_just_pressed("dev_radical") else "drifter"
		var x: float = p.x + p.face * 220
		var e: Dictionary = sim.Foes.make_radical(sim, x, p.y - 20) if kind == "radical" else sim.Foes.make_drifter(sim, x, p.y - 60)
		sim.enemies.append(e)
		sim.toast("a %s, level %d" % [kind, e.lvl])
	if Input.is_action_just_pressed("dev_oxidizer") or Input.is_action_just_pressed("dev_brine"):
		var brine := Input.is_action_just_pressed("dev_brine")
		dev.clear()
		dev.drop_boss()
		sim.unbond()
		dev.warp(7940.0 if brine else 4940.0, -1140.0 if brine else 398.0)
		sim.cam = clampf(p.x + 11 - sim.W / 2, 0, sim.WORLD_W - sim.W)
		sim.cam_y = (sim.WORKS_Y - 240) if brine else 0.0
		dev.summon_boss("brine" if brine else "ox")
		sim.toast(("BRINE" if brine else "THE OXIDIZER") + " — level %d" % sim.boss.lvl)
	if Input.is_action_just_pressed("dev_memory"):
		if sim.memory == null:
			sim.Machinery.start_memory(sim)
		else:
			sim.Machinery.end_memory(sim)
	if Input.is_action_just_pressed("dev_clear"):
		dev.clear()
		dev.drop_boss()
	if Input.is_action_just_pressed("dev_lvl_up") or Input.is_action_just_pressed("dev_lvl_down"):
		var lv := clampi(sim.lvl_of(sim.char_now().id) + (1 if Input.is_action_just_pressed("dev_lvl_up") else -1), 1, sim.MAX_LEVEL)
		dev.set_lvl(lv)
		sim.toast("the party is level %d" % lv)
	if Input.is_action_just_pressed("dev_god"):
		god_mode = not god_mode
		sim.toast("invincible" if god_mode else "mortal again")
		if not god_mode:
			dev.mortal()
	if god_mode:
		p.iframe = maxf(p.iframe, 0.2)

	if Input.is_action_just_pressed("dev_place") and places.size():
		place = (place + (-1 if Input.is_key_pressed(KEY_SHIFT) else 1) + places.size()) % places.size()
		var m: Dictionary = places[place]
		sim.unbond()
		dev.warp(m.x, m.y)
		sim.cam = clampf(m.x + 11 - sim.W / 2, 0, sim.WORLD_W - sim.W)
		sim.cam_y = clampf(m.y - 300, sim.CAM_TOP, sim.CAM_BOT)
		sim.area_key = ""        # say the name again on arrival


func _status() -> String:
	var who: Array = []
	for i in sim.party.size():
		var n: String = sim.CHARS[sim.party[i]].name
		who.append(("[%d %s]" % [i + 1, n]) if i == sim.active else ("%d %s" % [i + 1, n]))
	var form := "" if sim.player.form == "H" else "   as %s %.0fs" % [sim.player.form.to_upper(), sim.player.form_t]
	return "  ".join(who) + form
