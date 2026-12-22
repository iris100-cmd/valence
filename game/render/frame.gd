extends RefCounted
## One frame, in the prototype's order (its step(): "draw"), with the same
## transforms — translate(shake), the background, translate(0, -camY), the
## world, restore, the vignette. The game, the screenshot tool and the tests
## all draw through here, so there is one order and it is the prototype's.
##
## The map editor's grid and pieces are drawn by drawEditor, between the
## warnings and the player (render/paint/editor.gd).

const View := preload("res://render/view.gd")
const Backdrop := preload("res://render/paint/backdrop.gd")
const Town := preload("res://render/paint/town.gd")
const Works := preload("res://render/paint/works.gd")
const Ground := preload("res://render/paint/ground.gd")
const Actors := preload("res://render/paint/actors.gd")
const Foes := preload("res://render/paint/foes.gd")
const Effects := preload("res://render/paint/effects.gd")
const Machinery := preload("res://render/paint/machinery.gd")
const Overlays := preload("res://render/paint/overlays.gd")
const Story := preload("res://render/paint/story.gd")
const Gacha := preload("res://render/paint/gacha.gd")
const EditorPaint := preload("res://render/paint/editor.gd")
const Atmosphere := preload("res://render/paint/atmosphere.gd")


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
	c.begin_frame()
	c.set_transform_identity()
	c.save()
	c.translate(shake.x, shake.y)
	run.call("background", Backdrop.draw_background)
	c.translate(0, -v.cam_y)
	run.call("solids", Ground.draw_solids)
	run.call("breakables", Ground.draw_breakables)
	run.call("hazards", Ground.draw_hazards)
	run.call("works", Works.draw_works)
	run.call("deposits", Machinery.draw_deposits)
	if v.look == "painted":
		run.call("trees", Atmosphere.draw_town_trees)
	run.call("town", Town.draw_town)
	run.call("nodes", Machinery.draw_nodes)
	# the painted look (render/look.gd) grades the places, and not the people
	# drawn from here on - not the prototype's
	if v.look == "painted":
		run.call("grade", Atmosphere.draw_grade)
	run.call("npcs", Story.draw_npcs)
	run.call("ions", Foes.draw_ions)
	run.call("drops", Foes.draw_drops)
	run.call("enemies", Foes.draw_enemies)
	run.call("boss", Foes.draw_boss)
	run.call("cutters", Machinery.draw_cutters)
	run.call("warns", Effects.draw_warns)
	run.call("editor", EditorPaint.draw_editor)
	run.call("player", Actors.draw_player)
	run.call("carry", Machinery.draw_carry)
	run.call("interact", Machinery.draw_interact_hint)
	run.call("hold", Story.draw_hold)
	run.call("zones", Effects.draw_zones)
	run.call("beams", Effects.draw_beams)
	run.call("statuses", Effects.draw_statuses)
	run.call("bolts", Effects.draw_bolts)
	run.call("waves", Effects.draw_waves)
	run.call("parts", Actors.draw_parts)
	c.restore()
	if v.look == "painted":
		run.call("air", Atmosphere.draw_air)
	if v.sim.map_open:
		run.call("map", Overlays.draw_map)
	run.call("memory", Overlays.draw_memory)
	run.call("vignette", Backdrop.draw_vignette)
	run.call("gacha", Gacha.draw_gacha)
	c.flush()
