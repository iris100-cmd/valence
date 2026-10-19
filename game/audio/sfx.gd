extends Node
## Plays what the simulation said happened.
##
## Each tick main.gd hands over sim.sounds — names, in the order the game
## made them — and each becomes the prototype's synth calls (core/sounds.gd),
## rendered once (audio/synth.gd) and kept. Every sound in the fixed table is
## rendered on a worker thread while the title card is up, so the first jump
## doesn't stall the frame; one with a number in its name ("ding:3") is
## rendered the first time it is wanted, and they are all short.
##
## Muting is the prototype's: M, and a muted game makes no sound at all —
## not even the ones already sounding stop, as Web Audio's didn't.

const Sounds := preload("res://core/sounds.gd")
const Synth := preload("res://audio/synth.gd")

const VOICES := 24         # more at once than the busiest fight makes

var _cache := {}           # name → AudioStreamWAV
var _lock := Mutex.new()
var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _task := -1


func _ready() -> void:
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_voices.append(p)
	var names: Array = Sounds.T.keys()
	for i in 15:
		names.append("ding:%d" % i)
	for i in range(1, 7):
		names.append("deposit_crack:%d" % i)
	names.append_array(["warn:1.15", "warn:1.3"])
	_task = WorkerThreadPool.add_group_task(func(i): _render(names[i]), names.size(), -1, true,
		"render the sounds")


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_group_task_completion(_task)
		_task = -1


func _render(name: String) -> AudioStreamWAV:
	_lock.lock()
	var have: Variant = _cache.get(name)
	_lock.unlock()
	if have != null:
		return have
	# the same noise every time a sound plays, but not the same noise in
	# every sound
	var w := Synth.stream(Synth.render(Sounds.calls(name), hash(name)))
	_lock.lock()
	if not _cache.has(name):
		_cache[name] = w
	w = _cache[name]
	_lock.unlock()
	return w


## everything the sim said this tick
func play_all(names: Array, muted: bool) -> void:
	if muted:
		return
	for n in names:
		play(n)


func play(name: String) -> void:
	if not Sounds.has(name):
		push_warning("no sound called " + name)
		return
	var p := _voices[_next]
	_next = (_next + 1) % VOICES
	p.stream = _render(name)
	p.play()
