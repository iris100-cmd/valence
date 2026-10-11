extends RefCounted
## One frame, in the prototype's order (its step(): "draw"), with the same
## transforms — translate(shake), the background, translate(0, -camY), the
## world, restore, the vignette. The game, the screenshot tool and the tests
## all draw through here, so there is one order and it is the prototype's.
##
## Layers the port hasn't reached yet are listed where they go.

const View := preload("res://render/view.gd")
const Backdrop := preload("res://render/paint/backdrop.gd")
const Town := preload("res://render/paint/town.gd")
const Works := preload("res://render/paint/works.gd")
const Ground := preload("res://render/paint/ground.gd")
const Actors := preload("res://render/paint/actors.gd")
const Foes := preload("res://render/paint/foes.gd")
const Effects := preload("res://render/paint/effects.gd")


## layer_timer, if given, is called as layer_timer.call(name, fn) and must call
## fn.call(v) — the benchmark uses it to time each layer
static func paint(v: View, shake: Vector2, layer_timer: Variant = null) -> void:
	var c = v.c
	var run := func(name: String, fn: Callable):
		if layer_timer != null:
			layer_timer.call(name, fn)
		else:
			fn.call(v)
	v.frame()
	c.set_transform_identity()
	c.save()
	c.translate(shake.x, shake.y)
	run.call("background", Backdrop.draw_background)
	c.translate(0, -v.cam_y)
	run.call("solids", Ground.draw_solids)
	run.call("breakables", Ground.draw_breakables)
	run.call("hazards", Ground.draw_hazards)
	run.call("works", Works.draw_works)
	# drawDeposits — stage 3
	run.call("town", Town.draw_town)
	# drawNodes — stage 3; drawNpcs — stage 4
	run.call("ions", Foes.draw_ions)
	run.call("drops", Foes.draw_drops)
	run.call("enemies", Foes.draw_enemies)
	run.call("boss", Foes.draw_boss)
	# drawCutters — stage 3
	run.call("warns", Effects.draw_warns)
	# drawEditor — stage 4
	run.call("player", Actors.draw_player)
	# drawCarry, drawInteractHint, drawHold — stages 3 and 4
	run.call("zones", Effects.draw_zones)
	run.call("beams", Effects.draw_beams)
	run.call("statuses", Effects.draw_statuses)
	run.call("bolts", Effects.draw_bolts)
	run.call("waves", Effects.draw_waves)
	run.call("parts", Actors.draw_parts)
	c.restore()
	# drawMap, drawMemory — stages 3 and 4
	run.call("vignette", Backdrop.draw_vignette)
	# drawGacha — stage 4
