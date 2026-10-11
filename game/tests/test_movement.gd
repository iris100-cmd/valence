extends "res://tests/lib/case.gd"
## Movement, against reference/golden.json.
##
## This is reference/golden.js again, on the port: the same spot of open floor,
## the same way of becoming each character, the same presses on the same
## frames. golden.js stepped the prototype at exactly 1/60s a frame, and so
## does this, so the answers should agree to the pixel — the tolerance is the
## half-pixel golden.json declares, not a fudge.

const Ref := preload("res://tests/lib/reference.gd")
const Dev := preload("res://dev/dev.gd")

var g: Dictionary
var dev: Dev
var floor_: Dictionary
var mid: float


func _setup() -> bool:
	g = Ref.json("golden.json")
	if not check(g != null, "reference/golden.json reads"):
		return false
	dev = Dev.new(null, true)      # faithful: the prototype exactly
	dev.sandbox()
	floor_ = g.method.floor
	mid = floorf((floor_.x0 + floor_.x1) / 2 + 0.5)
	return true


## stand still on open floor: warp above it, fall, and wait out 30 quiet frames
func settle(x: float) -> Dictionary:
	dev.sim.input.release_all()
	dev.warp(x, floor_.y - 120)
	var calm := 0
	for i in 600:
		dev.tick()
		if dev.me().g:
			calm += 1
			if calm >= 30:
				break
	return dev.me()


## the prototype's key presses: a press sets the held flag AND this frame's edge,
## even if the key is already down — that's how the second press of a double
## jump lands while the first is still held
func press(action: String) -> void:
	dev.sim.input.set_action(action, true, true)


func release(action: String) -> void:
	dev.sim.input.set_action(action, false, false)


func jump(hold := 90, second := -1) -> Dictionary:
	var s0 := settle(mid)
	dev.reset_peak()
	press("jump")
	var left := false
	var f := 0
	while f < 400:
		if f == hold:
			release("jump")
		if f == second:
			press("jump")
		dev.tick()
		var s := dev.me()
		if not s.g:
			left = true
		elif left:
			break
		f += 1
	release("jump")
	return {"height": s0.y - dev.peak_y(), "air": f + 1}


func run_probe() -> Dictionary:
	var s0 := settle(floor_.x0 + 40)
	press("right")
	var top := 0.0
	var to_top := -1
	for f in range(1, 61):
		dev.tick()
		var vx: float = dev.me().vx
		if vx > top + 1e-9:
			top = vx
			to_top = f
	var s1 := dev.me()
	release("right")
	var stop_f := 0
	while stop_f < 120:
		dev.tick()
		if absf(dev.me().vx) < 1e-9:
			break
		stop_f += 1
	var s2 := dev.me()
	return {"topSpeed": top, "framesToTop": to_top, "distance1s": s1.x - s0.x,
		"stopFrames": stop_f + 1, "stopDistance": s2.x - s1.x}


func compare(who: String, got: Dictionary) -> void:
	var want: Dictionary = g.movement[who]
	var px: float = g.tolerance.movementPx
	near(got.fullJump, want.fullJump, px, "%s full jump" % who)
	eq(got.fullAirFrames, int(want.fullAirFrames), "%s airtime, frames" % who)
	near(got.tapJump, want.tapJump, px, "%s tapped jump" % who)
	near(got.topSpeed, want.topSpeed, px, "%s top speed" % who)
	eq(got.framesToTop, int(want.framesToTop), "%s frames to top speed" % who)
	near(got.distance1s, want.distance1s, px, "%s distance in a second" % who)
	eq(got.stopFrames, int(want.stopFrames), "%s frames to stop" % who)
	near(got.stopDistance, want.stopDistance, px, "%s stopping distance" % who)


func measure() -> Dictionary:
	var full := jump()
	var tap := jump(1)
	var m := {"fullJump": full.height, "fullAirFrames": full.air, "tapJump": tap.height}
	m.merge(run_probe())
	return m


func test_every_character_moves_like_the_prototype() -> void:
	if not _setup():
		return
	for id in dev.sim.CHARS:
		if not check(dev.become(id), "became %s" % id):
			continue
		compare(id, measure())


## Wick's air jump: sweep the second press across frames 2-40 and keep the
## best, as golden.js did, so this is the move's real ceiling
func test_wicks_double_jump() -> void:
	if not _setup():
		return
	if not check(dev.become("wick"), "became wick"):
		return
	var best := {"height": -1.0, "at": -1}
	for s in range(2, 41):
		var r := jump(90, s)
		if r.height > best.height:
			best = {"height": r.height, "at": s}
	near(best.height, g.movement.wick.doubleJump, g.tolerance.movementPx, "Wick's best double jump")
	eq(best.at, int(g.movement.wick.doubleJumpBestFrame), "the frame his second press lands on")


func test_water_moves_like_the_prototype() -> void:
	if not _setup():
		return
	if not check(dev.become("aqua"), "became aqua"):
		return
	if not check(dev.bond_now("water"), "bonded into water"):
		return
	compare("water", measure())
	eq(dev.me().form, "water", "still water at the end of measuring")
