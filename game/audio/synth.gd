extends RefCounted
## The prototype's tiny synth, as samples.
##
## The prototype made every sound on the spot with Web Audio: an oscillator
## through a gain envelope for blip(), a buffer of fading white noise through
## a low-pass filter for noise(). This renders the same thing into a buffer,
## once per sound, following what Web Audio does with those exact calls —
##
##   blip(freq, dur, type, vol, slide)
##     o.frequency.setValueAtTime(freq, t)
##     o.frequency.exponentialRampToValueAtTime(max(40, slide), t + dur)  (if slide)
##     g.gain.setValueAtTime(0.0001, t)
##     g.gain.exponentialRampToValueAtTime(vol || .08, t + .008)
##     g.gain.exponentialRampToValueAtTime(0.0001, t + dur)
##     o.start(t); o.stop(t + dur + .02)
##
##   noise(dur, vol)
##     dur seconds of (random*2 - 1) * (1 - i/n), a lowpass biquad at
##     1400Hz (Web Audio's default Q, 1), gain vol || .1
##
## Web Audio's oscillators are band-limited, so the square and the sawtooth
## here are too (PolyBLEP): a naive square at 1500Hz folds its harmonics back
## down as a whine the prototype never made. tests/test_sounds.gd measures
## the pitch, the envelope and the filter of what comes out.

const RATE := 44100


## the samples of one sound: every call in it starts at once, as they did in
## the prototype (each blip() took the context's currentTime)
static func render(calls: Array, seed_ := 1) -> PackedFloat32Array:
	var n := 0
	for c in calls:
		n = maxi(n, ceili(length(c) * RATE))
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	for c in calls:
		if c[0] == "blip":
			_blip(out, c)
		elif c[0] == "noise":
			_noise(out, c, rng)
	return out


static func length(c: Array) -> float:
	if c[0] == "blip":
		return float(c[2]) + 0.02
	if c[0] == "noise":
		return float(c[1])
	return 0.0


static func _blip(out: PackedFloat32Array, c: Array) -> void:
	var freq := float(c[1])
	var dur := float(c[2])
	var type: String = c[3] if c.size() > 3 and c[3] else "square"
	var vol: float = float(c[4]) if c.size() > 4 and c[4] else 0.08
	var slide: float = float(c[5]) if c.size() > 5 and c[5] else 0.0
	var m := mini(out.size(), ceili((dur + 0.02) * RATE))
	var att := ceili(0.008 * RATE)
	var end := ceili(dur * RATE)
	# exponential ramps are a constant ratio per sample
	var f := freq
	var f_step := pow(maxf(40.0, slide) / freq, 1.0 / (dur * RATE)) if slide else 1.0
	var g := 0.0001
	var g_up := pow(vol / 0.0001, 1.0 / (0.008 * RATE))
	var g_down := pow(0.0001 / vol, 1.0 / ((dur - 0.008) * RATE))
	var ph := 0.0
	for i in m:
		var dt := f / RATE
		var v := 0.0
		match type:
			"sine":
				v = sin(TAU * ph)
			"square":
				v = (1.0 if ph < 0.5 else -1.0) + _blep(ph, dt) - _blep(fmod(ph + 0.5, 1.0), dt)
			"sawtooth":
				# Web Audio's rises from 0 at the start of the cycle, so its
				# jump is half way through
				var t := fmod(ph + 0.5, 1.0)
				v = 2.0 * t - 1.0 - _blep(t, dt)
			"triangle":
				v = 1.0 - 4.0 * absf(fmod(ph + 0.25, 1.0) - 0.5)
		out[i] += v * g
		ph += dt
		if ph >= 1.0:
			ph -= 1.0
		if i < end:
			f *= f_step
			g = g * g_up if i < att else g * g_down
		else:
			g = 0.0001


## the step a band-limited waveform takes instead of a jump (PolyBLEP)
static func _blep(t: float, dt: float) -> float:
	if t < dt:
		t /= dt
		return t + t - t * t - 1.0
	if t > 1.0 - dt:
		t = (t - 1.0) / dt
		return t * t + t + t + 1.0
	return 0.0


static func _noise(out: PackedFloat32Array, c: Array, rng: RandomNumberGenerator) -> void:
	var dur := float(c[1])
	var vol: float = float(c[2]) if c.size() > 2 and c[2] else 0.1
	var n := mini(out.size(), floori(RATE * dur))
	# the biquad lowpass, as Web Audio defines it (its Q is in decibels)
	var w0 := TAU * 1400.0 / RATE
	var alpha := sin(w0) / (2.0 * pow(10.0, 1.0 / 20.0))
	var cw := cos(w0)
	var a0 := 1.0 + alpha
	var b0 := (1.0 - cw) / 2.0 / a0
	var b1 := (1.0 - cw) / a0
	var b2 := b0
	var a1 := -2.0 * cw / a0
	var a2 := (1.0 - alpha) / a0
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0
	for i in n:
		var x := (rng.randf() * 2.0 - 1.0) * (1.0 - float(i) / n)
		var y := b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
		x2 = x1
		x1 = x
		y2 = y1
		y1 = y
		out[i] += y * vol


## the samples as something Godot can play
static func stream(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, clampi(roundi(samples[i] * 32767.0), -32768, 32767))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	return w
