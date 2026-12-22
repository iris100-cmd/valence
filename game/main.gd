extends Node2D
## The running game: owns the simulation, feeds it this tick's input, draws
## the world it left behind, and puts the interface over it (ui/screen.gd).
## It starts where the prototype's page did — at the title card, with the
## files saved on this machine — and the end card's R starts it over, as the
## prototype's reload did. A handful of dev keys sit alongside (H lists them).
##
## The drawing order is the prototype's step(), with the same transforms:
## translate(shake), background, translate(0, -camY), the world, restore,
## vignette, the pull animation; then the HTML that sat over its canvas.

const Sim := preload("res://core/sim/sim.gd")
const Dev := preload("res://dev/dev.gd")
const Controls := preload("res://core/controls.gd")
const Canvas2D := preload("res://render/canvas2d.gd")
const View := preload("res://render/view.gd")
const Frame := preload("res://render/frame.gd")
const Hud := preload("res://ui/hud.gd")
const Screen := preload("res://ui/screen.gd")
const Saves := preload("res://core/sim/saves.gd")
const Sfx := preload("res://audio/sfx.gd")
const Bench := preload("res://dev/bench.gd")

var sim: Sim
var screen: Screen
var ui_layer: CanvasLayer
var store = Saves.FileStore.new()
## a click the interface took: the physics frame its press lands on, which the
## game mustn't see as an attack. (An event read during frame N is "just
## pressed" on frame N + 1 — measured — so that's the one to keep from it.)
var _ui_click_frame := -1
var dev: Dev
var canvas: Canvas2D
var view: View
var hud: Hud
var sfx: Sfx = null          # none while the tools are photographing or timing it

## what the simulation and the world's drawing have cost since dev/bench.gd last looked (µs)
var cost := {"step": 0, "draw": 0}

var look := "prototype"  # dev: L flips to the painted look (render/look.gd) and back
var pixels := false      # dev: U - the painted look in pixel art, or smooth (you preferred smooth)
var pixel_layer: CanvasLayer
var lineup := 0          # dev: which four of the ten are fielded
var god_mode := false    # dev: nothing lands
var place := -1          # dev: the last place T took you
var places: Array = []


func _ready() -> void:
	Controls.install()
	canvas = Canvas2D.new(self)
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)
	screen = Screen.new()
	ui_layer.add_child(screen)
	_pixel_filter()
	screen.on_new = func(name: String): sim.new_game(name)
	screen.on_sandbox = func(): sim.start_sandbox()
	screen.on_load = func(name: String):
		if sim.load_game(name):
			sim.start_game(true)
	_boot()
	hud = Hud.new()
	add_child(hud)
	hud.help_lines = HELP
	get_tree().root.size_changed.connect(_fit)
	_fit()
	# --look=painted: the painted look from the start (for --frame-bench to time it)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--look="):
			look = a.substr(7)
			view.look = look
	var tool_run := false
	for a in OS.get_cmdline_user_args():
		tool_run = tool_run or a.begins_with("--shots=") or a == "--bench" or a.begins_with("--ui-shots=") \
			or a == "--frame-bench"
	if not tool_run:
		sfx = Sfx.new()
		add_child(sfx)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots(a.substr(8))
		elif a == "--bench":
			_bench()
		elif a.begins_with("--ui-shots="):
			_ui_shots(a.substr(11))
		elif a == "--frame-bench":
			add_child(Bench.new(self))
	# the phone's bench build (tools/phone-bench.js): the same, with the sound on
	if OS.has_feature("bench"):
		add_child(Bench.new(self))


## the page loading: a fresh world, at the title card
func _boot() -> void:
	sim = Sim.new()
	sim.store = store
	sim.state = "title"
	sim.Editor.load_user_map(sim)            # the map you drew, laid over the world before anything else
	dev = Dev.new(sim)
	view = View.new(canvas, sim)
	view.look = look
	screen.attach(sim)
	screen.anim.clear()
	places = dev.landmarks().filter(func(m): return not is_nan(m.x))
	lineup = 0
	place = -1
	if is_inside_tree():
		_fit()


# ── how long a frame costs ────────────────────────────────────────────────
# `godot --path game -- --bench` walks right through every named place for
# 1.5 seconds each and prints what the simulation and the drawing cost per
# frame. Drawing is GDScript building canvas commands every frame, and a
# phone is several times slower than a laptop, so this is the number to watch.

func _bench() -> void:
	set_physics_process(false)
	hud.visible = false
	ui_layer.visible = false
	sim.start_sandbox()
	sim.story_on = false             # the sandbox's beat-41 conversation would freeze the walk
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
		# (per draw: waiting for each frame to be drawn takes two, so dividing
		# by frames read every layer double)
		var layers: Array = []
		for k in layer_us:
			if layer_us[k] / 1000.0 / _draws >= 0.25:
				layers.append("%s %.1f" % [k, layer_us[k] / 1000.0 / _draws])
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
	ui_layer.visible = false
	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(spec_path))
	# faithful: photographed against the prototype, so its bugs are drawn too —
	# unless the spec asks for the game as shipped
	sim = Sim.new(spec.get("faithful", true))
	sim.setup_sandbox()
	# look: "painted" photographs the painted look instead (for looking at, not comparing)
	# keep: false draws the ground fresh every frame, as it used to be, for
	# tools/shots.js to hold the kept ground to;
	Canvas2D.keeping = spec.get("keep", true)
	# shade: false works out two-circle gradients on the CPU, as they used to
	# be, for tools/shots.js to hold the shader to
	Canvas2D.shading = spec.get("shade", true)
	var suffix: String = spec.get("suffix", "godot")
	dev = Dev.new(sim)
	view = View.new(canvas, sim)
	view.look = spec.get("look", "prototype")
	pixels = spec.get("pixels", false)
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
		sim.cam += spec.get("nudge", 0.0)       # off the pixel grid, where play puts it
		queue_redraw()
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var want := Vector2i(int(sim.W), 540)
		if img.get_size() != want:
			img.resize(want.x, want.y, Image.INTERPOLATE_BILINEAR)
		img.save_png(spec.out.path_join(s.name + ("." + suffix + ".png" if width == 960 else ".wide%d.png" % width)))
	get_tree().quit()


# ── the interface, photographed, for tools/ui-shots.js ──────────────────
# `godot --path game -- --ui-shots=spec.json` stands the game in each state
# reference/ui.js photographed the prototype in — the same scenario, replayed
# by the same runner up to that moment — draws the world and the interface,
# and saves the window.

func _ui_shots(spec_path: String) -> void:
	const Scenarios := preload("res://tests/lib/scenarios.gd")
	set_physics_process(false)
	hud.visible = false
	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(spec_path))
	for sc in spec.scenarios:
		if spec.get("only", "") != "" and not sc.name.contains(spec.only):
			continue
		for k in sc.ops.size():
			if sc.ops[k].op != "ui":
				continue
			var upto: Dictionary = sc.duplicate(true)
			upto.ops = sc.ops.slice(0, k)
			var r := Scenarios.new()
			r.run(upto)
			sim = r.dev.sim
			dev = r.dev
			view = View.new(canvas, sim)
			screen.attach(sim)
			screen.anim.clear()
			screen._fades.clear()
			screen.paint(0.0)
			screen.paint(1.3)
			queue_redraw()
			screen.queue_redraw()
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			if img.get_size() != Vector2i(960, 540):
				img.resize(960, 540, Image.INTERPOLATE_BILINEAR)
			img.save_png(spec.out.path_join("%s--%s.godot.png" % [sc.name, sc.ops[k].label]))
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
	sm.editing = false
	sm.ed_drag = null
	sm.grid = 20
	sm.user_map = []
	sm.Editor.apply_user_map(sm)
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
			"editor":
				sm.editing = true
				sm.ed_brush = f.brush
				sm.ed_mouse = Vector2(f.mouse[0], f.mouse[1])
				sm.ed_drag = {"x0": float(f.drag[0]), "y0": float(f.drag[1])} if f.drag != null else null
				sm.user_map = f.map.map(func(m): return m.duplicate())
				sm.Editor.apply_user_map(sm)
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


func _input(e: InputEvent) -> void:
	if e is InputEventKey and screen.title_key(e):
		get_viewport().set_input_as_handled()
		return
	if e is InputEventMouseMotion:
		screen.mouse = e.position
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		screen.mouse = e.position
		screen.anim.name_focus = false          # a click anywhere else leaves the name field
		if screen.click(e.position):
			_ui_click_frame = Engine.get_physics_frames() + 1


func _physics_process(delta: float) -> void:
	if hud.places_open:
		if Input.is_action_just_pressed("dev_place") or Input.is_action_just_pressed("cancel"):
			hud.close_places()
		elif Input.is_action_just_pressed("confirm"):
			hud.choose_focused()
		return
	# the end card: R plays it again (the prototype reloaded the page)
	if sim.state == "end" and Input.is_physical_key_pressed(KEY_R) and not _r_down:
		_r_down = true
		_boot()
		return
	_r_down = Input.is_physical_key_pressed(KEY_R)
	for a in Controls.SIM_ACTIONS:
		sim.input.set_action(a, Input.is_action_pressed(a), Input.is_action_just_pressed(a))
	# a Mac trackpad has one button: ctrl+click is the right click
	var ctrl := Input.is_key_pressed(KEY_CTRL)
	var click_held := Input.is_action_pressed("light")
	var click_now := Input.is_action_just_pressed("light")
	if Engine.get_physics_frames() <= _ui_click_frame:
		# AMENDMENT — a click on the interface is only a click on the
		# interface. The prototype's menus took the click AND its mousedown
		# reached the game as an attack: in the bond menu, where a click is
		# also "bond", pressing ◀ or ▶ to browse bonded you into whatever was
		# showing first. (In faithful mode nothing here differs: the parity
		# runners drive the simulation directly.)
		click_held = false
		click_now = false
	sim.input.set_action("light", click_held and not ctrl, click_now and not ctrl)
	sim.input.set_action("heavy", Input.is_action_pressed("heavy") or (click_held and ctrl),
		Input.is_action_just_pressed("heavy") or (click_now and ctrl))
	# the editor draws with the mouse alone, and erases with the other button
	var draw_held := Input.is_action_pressed("ed_draw") and Engine.get_physics_frames() > _ui_click_frame
	var draw_now := Input.is_action_just_pressed("ed_draw") and Engine.get_physics_frames() > _ui_click_frame
	sim.input.set_action("ed_draw", draw_held and not ctrl, draw_now and not ctrl)
	sim.input.set_action("ed_erase", Input.is_action_pressed("ed_erase") or (draw_held and ctrl),
		Input.is_action_just_pressed("ed_erase") or (draw_now and ctrl))
	sim.aim = _aim()
	sim.ed_mouse = get_local_mouse_position()
	if sim.state == "play" and not sim.editing:
		_dev_keys()
	var t0 := Time.get_ticks_usec()
	sim.step(delta)
	cost.step += Time.get_ticks_usec() - t0
	if sfx != null:
		sfx.play_all(sim.sounds, sim.muted)
	sim.sounds.clear()


var _r_down := false


func _process(_delta: float) -> void:
	queue_redraw()
	pixel_layer.visible = pixels and view.look == "painted"
	if pixel_layer.visible:
		# a block is PIXEL of the game's pixels, however big the window draws them
		var scale: float = get_window().size.y / 540.0
		(pixel_layer.get_child(0) as ColorRect).material.set_shader_parameter("block", PIXEL * scale)


# ── the painted look in pixel art ─────────────────────────────────────────
# The board's "general art style" section is mostly pixel-art platformers.
# The painted look's world - not the interface, which is drawn on a layer
# above - is shown through a filter that samples it in blocks of PIXEL of the
# game's pixels and narrows its colours a little, so it reads as pixel art
# (a 960 x 540 view becomes 480 x 270 pixels). U turns it off and on.

const PIXEL := 2.0
# (narrowing the colours bands a smooth gradient - the sky came out in rings -
# so, as pixel artists do, it's dithered: a 4 x 4 ordered pattern nudges each
# block before it's rounded, and the bands break up into a fine weave)
const PIXEL_SHADER := """shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform float block = 2.0;
uniform float levels = 28.0;
const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
void fragment() {
	vec2 cell = floor(FRAGCOORD.xy / block);
	vec2 px = (cell + 0.5) * block;
	vec3 c = texture(screen, px * SCREEN_PIXEL_SIZE).rgb;
	int i = int(mod(cell.y, 4.0)) * 4 + int(mod(cell.x, 4.0));
	float d = (BAYER[i] / 16.0 - 0.47) / levels;
	COLOR = vec4(floor((c + d) * levels + 0.5) / levels, 1.0);
}
"""


func _pixel_filter() -> void:
	pixel_layer = CanvasLayer.new()
	pixel_layer.layer = 5            # over the world, under the interface (10)
	pixel_layer.visible = false
	add_child(pixel_layer)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = PIXEL_SHADER
	rect.material = m
	pixel_layer.add_child(rect)


var _draw_us := 0
var _draws := 0


func _draw() -> void:
	_draws += 1
	var t0 := Time.get_ticks_usec()
	_paint()
	_draw_us = Time.get_ticks_usec() - t0
	cost.draw += _draw_us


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
	"E  talk / use / read     B  bond     P  party     G  summon     N  map     M  mute     ESC  close     F2 or `  map editor",
	"dev:  [ ]  change who's in the party   T  go to a place (a list)   Y  the memory   L  painted look   U  pixels",
	"dev:  R  radical   F  drifter   O  fight the Oxidizer   I  fight Brine   C  clear   = -  party level   V  invincible   H  hide this",
]


func _dev_keys() -> void:
	if Input.is_action_just_pressed("dev_help"):
		hud.help_on = not hud.help_on
	if Input.is_action_just_pressed("dev_pixels"):
		pixels = not pixels
		sim.toast("pixel art" if pixels else "smooth")
	if Input.is_action_just_pressed("dev_look"):
		look = "prototype" if look == "painted" else "painted"
		view.look = look
		sim.toast("the painted look" if look == "painted" else "the prototype's look")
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
		_open_places()


## the teleport list (ui/hud.gd): every named place - the cave's several
## stretches told apart by where they are - and the two boss fights
func _open_places() -> void:
	var list: Array = []
	var seen := {}
	for i in places.size():
		var m: Dictionary = places[i]
		var name: String = m.name
		seen[name] = seen.get(name, 0) + 1
		if seen[name] > 1 or places.filter(func(o): return o.name == name).size() > 1:
			name += " · %d" % seen[name]
		list.append({"label": name, "go": func(): _go_place(i)})
	list.append({"label": "FIGHT THE OXIDIZER", "go": func(): _fight("ox")})
	list.append({"label": "FIGHT BRINE", "go": func(): _fight("brine")})
	hud.open_places(list, (place + 1) % places.size())


func _go_place(i: int) -> void:
	place = i
	var m: Dictionary = places[i]
	sim.unbond()
	dev.warp(m.x, m.y)
	sim.cam = clampf(m.x + 11 - sim.W / 2, 0, sim.WORLD_W - sim.W)
	sim.cam_y = clampf(m.y - 300, sim.CAM_TOP, sim.CAM_BOT)
	sim.area_key = ""        # say the name again on arrival


## the same as the dev keys O and I
func _fight(who: String) -> void:
	var brine := who == "brine"
	var p := sim.player
	dev.clear()
	dev.drop_boss()
	sim.unbond()
	dev.warp(7940.0 if brine else 4940.0, -1140.0 if brine else 398.0)
	sim.cam = clampf(p.x + 11 - sim.W / 2, 0, sim.WORLD_W - sim.W)
	sim.cam_y = (sim.WORKS_Y - 240) if brine else 0.0
	dev.summon_boss(who)
	sim.toast(("BRINE" if brine else "THE OXIDIZER") + " — level %d" % sim.boss.lvl)


func _status() -> String:
	var who: Array = []
	for i in sim.party.size():
		var n: String = sim.CHARS[sim.party[i]].name
		who.append(("[%d %s]" % [i + 1, n]) if i == sim.active else ("%d %s" % [i + 1, n]))
	var form := "" if sim.player.form == "H" else "   as %s %.0fs" % [sim.player.form.to_upper(), sim.player.form_t]
	return "  ".join(who) + form
