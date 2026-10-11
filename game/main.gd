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
const Backdrop := preload("res://render/paint/backdrop.gd")
const Town := preload("res://render/paint/town.gd")
const Works := preload("res://render/paint/works.gd")
const Ground := preload("res://render/paint/ground.gd")
const Actors := preload("res://render/paint/actors.gd")
const Hud := preload("res://ui/hud.gd")

var sim: Sim
var dev: Dev
var canvas: Canvas2D
var view: View
var hud: Hud

var lineup := 0          # dev: which four of the ten are fielded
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


func _physics_process(delta: float) -> void:
	for a in Controls.SIM_ACTIONS:
		sim.input.set_action(a, Input.is_action_pressed(a), Input.is_action_just_pressed(a))
	_dev_keys()
	sim.step(delta)
	for t in sim.toasts:
		hud.toast(t)
	sim.toasts.clear()
	sim.sounds.clear()      # sound is stage 4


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
	view.frame()
	var off := sim.shake_offset()
	canvas.set_transform_identity()
	canvas.save()
	canvas.translate(off.x, off.y)
	_layer("background", Backdrop.draw_background)
	canvas.translate(0, -view.cam_y)
	_layer("solids", Ground.draw_solids)
	_layer("breakables", Ground.draw_breakables)
	_layer("hazards", Ground.draw_hazards)
	_layer("works", Works.draw_works)
	_layer("town", Town.draw_town)
	_layer("player", Actors.draw_player)
	_layer("parts", Actors.draw_parts)
	canvas.restore()
	_layer("vignette", Backdrop.draw_vignette)


func _layer(name: String, fn: Callable) -> void:
	var t0 := Time.get_ticks_usec()
	fn.call(view)
	layer_us[name] = layer_us.get(name, 0) + Time.get_ticks_usec() - t0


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
	"A D / arrows  move        SPACE W  jump (hold for height)",
	"S + SPACE  drop through a grating",
	"1-4  swap        TAB Q E  next",
	"[ ]  change who's in the party        B  become water / stop",
	"T  next place    SHIFT+T  previous    H  hide this",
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
	if Input.is_action_just_pressed("dev_water"):
		if sim.player.form == "H":
			sim.bond_free("water")
		else:
			sim.unbond()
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
