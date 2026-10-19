extends "res://tests/lib/case.gd"
## The sounds. Where and when each one plays is held to the prototype by the
## parity scenarios (every blip() and noise() the prototype made, tick by
## tick — tests/lib/scenarios.gd); this is the rest: that every name the game
## can say has a sound, and that the synth makes the sound the calls describe
## — measured off the samples, not assumed from the code.

const Sounds := preload("res://core/sounds.gd")
const Synth := preload("res://audio/synth.gd")

const SOURCES := ["res://core/sim/", "res://core/", "res://ui/", "res://dev/"]


## every sfx("…") in the code, as written
func _names_in_code() -> Dictionary:
	var found := {}
	var re := RegEx.new()
	# the names a call can choose between: sfx("a"), sfx("a" if … else "b")
	re.compile("(?:sfx\\(|else )\"([a-z0-9_]+)(:%[sd])?\"")
	for dir in SOURCES:
		for f in DirAccess.get_files_at(dir):
			if not f.ends_with(".gd"):
				continue
			var src := FileAccess.get_file_as_string(dir + f)
			for line in src.split("\n"):
				if not line.contains("sfx("):
					continue
				var at := line.find("sfx(")
				for m in re.search_all(line, at):
					found[m.get_string(1) + (":" if m.get_string(2) else "")] = dir + f
	return found


func test_every_sound_the_game_makes_has_a_recipe() -> void:
	var names := _names_in_code()
	check(names.size() > 90, "found the sounds in the code (%d)" % names.size())
	for n in names:
		if n.ends_with(":"):
			check(Sounds.has(n + "2"), "%s… (in %s) works its sound out" % [n, names[n]])
		else:
			check(Sounds.T.has(n), "%s (in %s) has a sound" % [n, names[n]])
	# and nothing in the table is left over from something the game no longer does
	for n in Sounds.T:
		check(names.has(n), "%s is made somewhere" % n)


## the cycles a blip should have made between two moments, from its recipe
static func _cycles(c: Array, t0: float, t1: float) -> float:
	var f0 := float(c[1])
	var dur := float(c[2])
	var slide: float = float(c[5]) if c.size() > 5 else 0.0
	var sum := 0.0
	var i := int(t0 * Synth.RATE)
	while i < int(t1 * Synth.RATE):
		var tau := minf(float(i) / Synth.RATE, dur)
		sum += (f0 * pow(maxf(40, slide) / f0, tau / dur) if slide else f0) / Synth.RATE
		i += 1
	return sum


## the pitch: count the zero crossings in a stretch of it and compare the
## cycles with what the recipe's slide says should have gone by
func _pitch_ok(c: Array, a: float, b: float, what: String) -> void:
	var w := Synth.render([c])
	var cross: Array = []
	for i in range(int(a * Synth.RATE) + 1, int(b * Synth.RATE)):
		if (w[i - 1] < 0) != (w[i] < 0):
			cross.append(i - 1 + w[i - 1] / (w[i - 1] - w[i]))   # where it crossed, between samples
	if not check(cross.size() >= 8, "%s: crossings to count (%d)" % [what, cross.size()]):
		return
	var got := (cross.size() - 1) / 2.0
	var want := _cycles(c, cross[0] / Synth.RATE, cross[-1] / Synth.RATE)
	near(got / want, 1.0, 0.02, "%s: %.1f cycles where the recipe has %.1f" % [what, got, want])


func test_a_blip_slides_from_its_pitch_to_its_slide() -> void:
	for n in ["swap", "jump", "kill", "boss", "unbond", "kess", "type", "summon_open", "alarm"]:
		for c in Sounds.T[n]:
			if c[0] != "blip":
				continue
			var dur: float = c[2]
			# near the start, the middle, and towards the end (but not in the
			# last stretch, where it has faded to almost nothing) — or, for the
			# 12ms tick of the typing, all of it
			var spans := [[0.008, 0.3], [0.35, 0.65], [0.6, 0.9]] if dur > 0.05 else [[0.0, 1.0]]
			for at in spans:
				_pitch_ok(c, maxf(0.008, dur * at[0]), dur * at[1], "%s at %d%%" % [n, int(at[0] * 100)])


## the gain: up to the volume in 8ms, then exponentially down to nothing at
## the end — a sine's peaks trace it exactly
func test_a_blip_rises_and_fades_as_web_audio_did() -> void:
	for n in ["swap", "unbond", "kess"]:
		var c: Array = Sounds.T[n][0]
		var w := Synth.render([c])
		var dur: float = c[2]
		var vol: float = c[4]
		eq(w.size(), ceili((dur + 0.02) * Synth.RATE), "%s lasts the length it was asked for, and 20ms" % n)
		for at in [0.008, 0.008 + (dur - 0.008) * 0.25, 0.008 + (dur - 0.008) * 0.5, 0.008 + (dur - 0.008) * 0.75]:
			var want := vol * pow(0.0001 / vol, (at - 0.008) / (dur - 0.008))
			# the biggest peak in the cycle either side of that moment
			var span := int(Synth.RATE / 400.0)
			var mid := int(at * Synth.RATE)
			var peak := 0.0
			for i in range(maxi(0, mid - span), mini(w.size(), mid + span)):
				peak = maxf(peak, absf(w[i]))
			near(peak / want, 1.0, 0.12 if at > 0.008 else 0.02, "%s: %.4f loud at %.3fs" % [n, want, at])
		var tail := 0.0
		for i in range(ceili(dur * Synth.RATE), w.size()):
			tail = maxf(tail, absf(w[i]))
		check(tail < 0.0002, "%s is silent after its length (%.5f)" % [n, tail])


## the band-limited square: no harmonics folded back down. A naive square at
## 1500Hz puts energy between its own odd harmonics; this one mustn't.
func test_a_square_has_only_odd_harmonics() -> void:
	var c := ["blip", 1500.0, 0.3, "square", 0.05]
	var w := Synth.render([c])
	var n := 4096
	var from := int(0.05 * Synth.RATE)
	var on := 0.0
	var off := 0.0
	# a few probes: odd harmonics against the frequencies half way between
	for k in [1, 3, 5, 7, 9, 11, 13]:
		on += _power(w, from, n, 1500.0 * k)
		off += _power(w, from, n, 1500.0 * (k + 1))
	check(off < on * 0.001, "a square's even harmonics are empty (%s against %s)" % [off, on])
	var naive := PackedFloat32Array()
	naive.resize(w.size())
	for i in naive.size():
		naive[i] = 0.05 if fmod(i * 1500.0 / Synth.RATE, 1.0) < 0.5 else -0.05
	# where a naive square's harmonics above the Nyquist fold back to: 31 ×
	# 1500 = 46500, which a 44100 rate hears as 2400; 29 × 1500 as 600, and so on
	var alias := 0.0
	var naive_alias := 0.0
	for k in [27, 29, 31, 33]:
		var f := absf(1500.0 * k - Synth.RATE)
		alias += _power(w, from, n, f)
		naive_alias += _power(naive, from, n, f)
	# each against its own fundamental: the synth's fades, the naive one doesn't
	var ours := alias / _power(w, from, n, 1500.0)
	var theirs := naive_alias / _power(naive, from, n, 1500.0)
	check(theirs > 1e-4, "a naive square does fold back (%s of its fundamental)" % theirs)
	check(ours < theirs * 0.05, "the band-limited square folds back a twentieth of what a naive one does (%s)"
		% (ours / theirs))


## the power at one frequency over a Hann window (one bin of a DFT)
static func _power(w: PackedFloat32Array, from: int, n: int, f: float) -> float:
	var re := 0.0
	var im := 0.0
	for i in n:
		var h := 0.5 - 0.5 * cos(TAU * i / (n - 1))
		var a := TAU * f * i / Synth.RATE
		re += w[from + i] * h * cos(a)
		im += w[from + i] * h * sin(a)
	return re * re + im * im


## noise: as long as it was asked for, fading out in a straight line, low
## (through the 1400Hz filter), and as loud as its volume says
func test_noise_is_low_and_fades() -> void:
	var c := ["noise", 0.5, 0.1]
	var w := Synth.render([c], 7)
	eq(w.size(), floori(0.5 * Synth.RATE), "noise lasts the length it was asked for")
	var tenth := w.size() / 10
	var rms: Array = []
	for k in 10:
		var e := 0.0
		for i in range(k * tenth, (k + 1) * tenth):
			e += w[i] * w[i]
		rms.append(sqrt(e / tenth))
	for k in [1, 3, 5, 7]:
		# the fade is linear: each tenth's loudness is in proportion to how
		# much of the fade is left in it
		near(rms[k] / rms[0], (1 - (k + 0.5) / 10.0) / 0.95, 0.12, "noise fades in a straight line (tenth %d)" % k)
	var d := 0.0
	var e2 := 0.0
	for i in range(1, w.size()):
		d += (w[i] - w[i - 1]) * (w[i] - w[i - 1])
		e2 += w[i] * w[i]
	# white noise's sample-to-sample change has twice its own energy; through
	# a 1400Hz low-pass it is a few hundredths
	check(d / e2 < 0.15, "noise is low-passed (%.3f; white is 2)" % (d / e2))
	var loud := Synth.render([["noise", 0.5, 0.2]], 7)
	near(loud[1234] / w[1234], 2.0, 1e-4, "noise's volume is a straight gain")


## everything the game can play renders: the right length, no gaps, nothing
## that clips
func test_every_sound_renders() -> void:
	var names: Array = Sounds.T.keys()
	names.append_array(["ding:0", "ding:14", "deposit_crack:3", "warn:1.3"])
	for n in names:
		var calls := Sounds.calls(n)
		var want := 0
		for c in calls:
			want = maxi(want, ceili(Synth.length(c) * Synth.RATE))
		var w := Synth.render(calls)
		var peak := 0.0
		var bad := false
		for v in w:
			peak = maxf(peak, absf(v))
			bad = bad or is_nan(v)
		if not (check(w.size() == want, "%s is %d samples (%d)" % [n, want, w.size()])
				and check(not bad, "%s has no holes" % n)
				and check(peak < 0.5 and peak > 0.005, "%s is heard and never clips (%.3f)" % [n, peak])):
			return
	var s := Synth.stream(Synth.render(Sounds.calls("jump")))
	eq(s.mix_rate, Synth.RATE, "a stream at the synth's rate")
	eq(s.data.size(), Synth.render(Sounds.calls("jump")).size() * 2, "16 bits a sample")


## the player the game uses: every sound rendered on its worker threads while
## the title is up, kept, and played; a muted game plays nothing
func test_the_game_plays_them() -> void:
	const Sfx := preload("res://audio/sfx.gd")
	var sfx := Sfx.new()
	tree.root.add_child(sfx)
	await frames(2)
	sfx._exit_tree()                  # waits for the renders to finish
	sfx._task = -1
	var missing: Array = Sounds.T.keys().filter(func(n): return not sfx._cache.has(n))
	eq(missing, [], "every sound in the table rendered on the workers")
	var w: AudioStreamWAV = sfx._cache.get("kess")
	check(w != null and w.data.size() == ceili((1.4 + 0.02) * Synth.RATE) * 2, "kess's 1.4s note is 1.42s of 16-bit samples")
	sfx.play_all(["jump", "ding:3", "warn:1.15"], false)
	check(sfx._voices.any(func(p): return p.playing), "and they play")
	check(sfx._cache.has("ding:3"), "a sound with a number renders when it's first wanted")
	for p in sfx._voices:
		p.stop()
	sfx.play_all(["jump"], true)
	check(not sfx._voices.any(func(p): return p.playing), "muted, nothing plays")
	sfx.queue_free()
	await frames(1)
