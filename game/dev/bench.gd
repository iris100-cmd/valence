extends Node
## The frame benchmark: the game as it really runs - its own loop, the
## interface over it, vsync, whatever screen it's on - played by a bot
## through the heaviest scenes, with every frame timed. It's how the phones
## are measured (stage 5: "measure frame rate in the heaviest scenes"):
##
##   desktop   godot --path game -- --frame-bench
##   a phone   node tools/phone-bench.js   (builds the "Android bench" export,
##             whose feature tag "bench" starts this, installs it, runs it and
##             pulls the report back)
##
## Each scene runs a second to settle, then five measured. For each it reports
## the frame rate and how long frames really took (median, 95th percentile,
## worst, and how many ran long enough to miss 60), and what the game's own
## code cost a frame: the simulation, the world's drawing, the interface's -
## the headroom vsync hides - plus the renderer's CPU and GPU time where the
## driver tells, and draw calls. "first" is the drawing on arriving, when the
## ground on screen is drawn for the first time and kept (render/view.gd).
##
## The report is printed, a line per scene starting BENCH (adb logcat shows
## them), and written to user://bench.json after every scene, with "done"
## true once they've all run.

const Dev := preload("res://dev/dev.gd")

const SETTLE := 60
const MEASURE := 300

## the scenes: a named place walked back and forth, or a boss fought. The
## places are the heaviest on a laptop (the Open Road and Firstlight), the
## High Road's 37 cutters, and the Ionworks; then both bosses; then a lap of
## every named place, a second and a half each, for the worst of the rest.
const SCENES := [
	{"name": "firstlight", "place": "FIRSTLIGHT"},
	{"name": "the open road", "place": "THE OPEN ROAD"},
	{"name": "the high road", "place": "THE HIGH ROAD"},
	{"name": "the ionworks", "place": "THE IONWORKS"},
	{"name": "the oxidizer", "boss": "ox"},
	{"name": "brine", "boss": "brine"},
	{"name": "every place", "lap": true},
]

var main                 # main.gd: its sim, dev, screen and per-frame costs
var results: Array = []
var _bot := ""           # walk | fight
var _frame := 0          # frames into this scene
var _dir := 1
var _last := 0


func _init(m) -> void:
	main = m
	# before main's own physics step, so a press lands on the frame main reads it
	process_physics_priority = -1


func _ready() -> void:
	_run()


func _run() -> void:
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	main.hud.visible = false
	var sim = main.sim
	sim.start_sandbox()
	sim.story_on = false         # the sandbox's beat-41 conversation would stop the bot
	main.god_mode = true
	for sc in SCENES:
		if sc.get("lap", false):
			var lap := {"name": sc.name, "frames": []}
			for m in main.places:
				_at_place(m)
				_bot = "walk"
				var part: Dictionary = await _measure(90, false)
				lap.frames.append_array(part.frames)
			results.append(_summary(lap))
		else:
			if sc.has("boss"):
				_at_boss(sc.boss)
				_bot = "fight"
			else:
				for m in main.places:
					if m.name == sc.place:
						_at_place(m)
						break
				_bot = "walk"
			var r := await _measure(MEASURE, true)
			r.name = sc.name
			results.append(_summary(r))
		_release()
		main.dev.clear()
		main.dev.drop_boss()
		print("BENCH " + _line(results[-1]))
		_write(false)           # so far: a run cut short still leaves what it measured
	_report()
	get_tree().quit()


func _at_place(m: Dictionary) -> void:
	var sim = main.sim
	sim.state = "play"
	sim.unbond()
	main.dev.warp(m.x, m.y)
	sim.cam = clampf(m.x + 11 - sim.W / 2, 0, sim.WORLD_W - sim.W)
	sim.cam_y = clampf(m.y - 300, sim.CAM_TOP, sim.CAM_BOT)
	_frame = 0
	_dir = 1


## the same as the dev keys O and I
func _at_boss(who: String) -> void:
	var sim = main.sim
	var dev: Dev = main.dev
	sim.state = "play"
	dev.clear()
	dev.drop_boss()
	sim.unbond()
	var brine := who == "brine"
	dev.warp(7940.0 if brine else 4940.0, -1140.0 if brine else 398.0)
	sim.cam = clampf(sim.player.x + 11 - sim.W / 2, 0, sim.WORLD_W - sim.W)
	sim.cam_y = (sim.WORKS_Y - 240) if brine else 0.0
	dev.summon_boss(who)
	_frame = 0
	_dir = 1


## n frames of the real loop; with `settle`, a second first that isn't counted
## except for the drawing on arrival
func _measure(n: int, settle: bool) -> Dictionary:
	var first := -1.0
	var frames: Array = []
	var total := n + (SETTLE if settle else 0)
	_last = Time.get_ticks_usec()
	main.cost = {"step": 0, "draw": 0}
	for i in total:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var c: Dictionary = main.cost
		c.ui = main.screen.paint_us
		main.cost = {"step": 0, "draw": 0}
		if first < 0 and c.draw > 0:
			first = c.draw / 1000.0
		if i >= total - n:
			var vp := get_viewport().get_viewport_rid()
			frames.append({
				"ms": (now - _last) / 1000.0,
				"step": c.step / 1000.0, "draw": c.draw / 1000.0, "ui": c.ui / 1000.0,
				"rcpu": RenderingServer.viewport_get_measured_render_time_cpu(vp),
				"rgpu": RenderingServer.viewport_get_measured_render_time_gpu(vp),
				"calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			})
		_last = now
	return {"frames": frames, "first": first}


func _physics_process(_delta: float) -> void:
	if _bot == "":
		return
	_frame += 1
	var sim = main.sim
	var p = sim.player           # (an object of its own, not one of the prototype's dictionaries)
	if _bot == "walk":
		# a second and a half each way: the camera moves, and so does the world under it
		if _frame % 90 == 0:
			_dir = -_dir
		_hold("right", _dir > 0)
		_hold("left", _dir < 0)
	else:
		# close in on the boss, swinging, and hop now and then
		var bx: float = sim.boss.x if sim.boss != null else p.x
		var gap: float = bx - p.x
		_hold("right", gap > 90)
		_hold("left", gap < -90)
		_hold("light", _frame % 12 < 2)
		_hold("jump", _frame % 70 < 8)


func _hold(action: String, on: bool) -> void:
	if on and not Input.is_action_pressed(action):
		Input.action_press(action)
	elif not on and Input.is_action_pressed(action):
		Input.action_release(action)


func _release() -> void:
	_bot = ""
	for a in ["left", "right", "light", "jump"]:
		Input.action_release(a)


# ── the report ────────────────────────────────────────────────────────────

static func _pct(xs: Array, q: float) -> float:
	if xs.is_empty():
		return 0.0
	var s := xs.duplicate()
	s.sort()
	return s[clampi(int(ceilf(q * s.size())) - 1, 0, s.size() - 1)]


static func _mean(xs: Array) -> float:
	return 0.0 if xs.is_empty() else xs.reduce(func(a, b): return a + b, 0.0) / xs.size()


func _summary(r: Dictionary) -> Dictionary:
	var f: Array = r.frames
	var ms := f.map(func(x): return x.ms)
	var cpu := f.map(func(x): return x.step + x.draw + x.ui)
	var elapsed: float = ms.reduce(func(a, b): return a + b, 0.0)
	return {
		"name": r.name,
		"fps": f.size() / maxf(elapsed / 1000.0, 1e-6),
		"frame_p50": _pct(ms, 0.5), "frame_p95": _pct(ms, 0.95), "frame_max": _pct(ms, 1.0),
		# a frame that took more than 1.25 sixtieths missed 60 (on any refresh rate)
		"slow_pct": 100.0 * ms.filter(func(x): return x > 1250.0 / 60.0).size() / maxf(f.size(), 1),
		"step": _mean(f.map(func(x): return x.step)),
		"draw": _mean(f.map(func(x): return x.draw)),
		"ui": _mean(f.map(func(x): return x.ui)),
		"cpu_p95": _pct(cpu, 0.95),
		"render_cpu": _mean(f.map(func(x): return x.rcpu)),
		"render_gpu": _mean(f.map(func(x): return x.rgpu)),
		"calls": _mean(f.map(func(x): return x.calls)),
		"first": r.get("first", -1.0),
		"frames": f,           # every frame, for looking closer (not printed)
	}


static func _line(s: Dictionary) -> String:
	return "%-14s %5.1f fps   frame %5.1f / %5.1f / %6.1f ms   slow %4.1f%%   code %4.1f + %4.1f + %4.1f = p95 %5.1f ms   render %4.1f cpu %4.1f gpu   %4d calls   first %5.1f ms" % [
		s.name, s.fps, s.frame_p50, s.frame_p95, s.frame_max, s.slow_pct, s.step, s.draw, s.ui, s.cpu_p95,
		s.render_cpu, s.render_gpu, int(s.calls), s.first]


func _report() -> void:
	var info := _device()
	print("BENCH %s · %s · %s · %s · %.0fHz · window %s, view %s" % [info.model, info.os, info.gpu, info.renderer,
		info.refresh, info.window, info.view])
	print("BENCH frame times are median / 95th percentile / worst; slow = frames that missed 60;")
	print("BENCH code = simulation + world drawing + interface, a frame's mean, and its 95th percentile")
	_write(true)
	print("BENCH done: %s" % ProjectSettings.globalize_path("user://bench.json"))


func _write(done: bool) -> void:
	var f := FileAccess.open("user://bench.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"device": _device(), "scenes": results, "done": done}, " "))
		f.close()


func _device() -> Dictionary:
	return {
		"model": OS.get_model_name(),
		"os": "%s %s" % [OS.get_name(), OS.get_version()],
		"cpu": OS.get_processor_name(),
		"gpu": RenderingServer.get_video_adapter_name(),
		"renderer": ProjectSettings.get_setting("rendering/renderer/rendering_method"),
		"refresh": DisplayServer.screen_get_refresh_rate(),
		"window": "%dx%d" % [get_window().size.x, get_window().size.y],
		"view": "%dx%d" % [int(main.sim.W), int(main.sim.H)],
		"when": Time.get_datetime_string_from_system(),
	}
