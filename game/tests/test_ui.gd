extends "res://tests/lib/case.gd"
## The interface, against the prototype's: reference/ui.js put the prototype
## in twelve states — a new game, talking, a party, water, the boss bar, the
## three menus, the sandbox, the map, the end, the title — and read every
## visible element's box, opacity, text, colour and font out of its browser.
## This puts the port in the same states (tests/lib/scenarios.gd) and lays
## its interface out (ui/), and every element has to be there, in the same
## place to within a pixel, as opaque, saying the same thing in the same colour
## and font. (How it looks, pixel for pixel, is tools/ui-shots.js.)

const Ref := preload("res://tests/lib/reference.gd")
const Scenarios := preload("res://tests/lib/scenarios.gd")

const TOL := 1.0            # px
## animations still running when the page was read: their opacity is a moment, not a state
const BLINKS := ["#dlgNext", "#end>start"]
## and the title's orbit is turning: its box (a rotated ellipse's bounds) is a moment too
const TURNING := ["#title>card-mark>ring"]


func test_every_element_is_where_the_prototypes_was() -> void:
	var scenarios: Variant = Ref.json("ui-scenarios.json")
	var golden: Variant = Ref.json("ui-runs.json")
	if not check(scenarios != null and golden != null, "reference/ui-scenarios.json and ui-runs.json read"):
		return
	var only := OS.get_environment("SCENARIO")
	for sc in scenarios:
		if only != "" and not sc.name.contains(only):
			continue
		var got: Array = Scenarios.new().run(sc)
		var want: Array = golden.results[sc.name]
		for i in want.size():
			var label: String = "%s / %s" % [sc.name, want[i].label]
			var problems := compare(got[i].ui if i < got.size() else {}, want[i].ui)
			check(problems.is_empty(), "%s: %d elements, %s" % [label, want[i].ui.size(),
				"all match" if problems.is_empty() else "%d wrong — %s" % [problems.size(), "\n         ".join(problems.slice(0, 12))]])


static func compare(ours: Dictionary, theirs: Dictionary) -> Array:
	var out: Array = []
	for k in theirs:
		var t: Dictionary = theirs[k]
		if not ours.has(k):
			out.append("%s missing (theirs %s,%s %sx%s)" % [k, t.x, t.y, t.w, t.h])
			continue
		var o: Dictionary = ours[k]
		var bad: Array = []
		for f in ([] if k in TURNING else ["x", "y", "w", "h"]):
			if absf(float(o[f]) - float(t[f])) > TOL:
				bad.append("%s %.1f/%s" % [f, o[f], t[f]])
		if not k in BLINKS and absf(float(o.op) - float(t.op)) > 0.05:
			bad.append("op %.2f/%s" % [o.op, t.op])
		if t.text != "" and o.text != t.text:
			bad.append("text %s/%s" % [JSON.stringify(o.text), JSON.stringify(t.text)])
		if t.text != "" and o.color != null and not _same_colour(o.color, t.color):
			bad.append("colour %s/%s" % [o.color, t.color])
		if t.text != "" and o.font != "" and o.font != t.font:
			bad.append("font %s/%s" % [o.font, t.font])
		if not bad.is_empty():
			out.append("%s: %s" % [k, ", ".join(bad)])
	for k in ours:
		if not theirs.has(k):
			out.append("%s extra (ours %.1f,%.1f %.1fx%.1f)" % [k, ours[k].x, ours[k].y, ours[k].w, ours[k].h])
	return out


static func _same_colour(a: Variant, b: String) -> bool:
	var ca := Color(a) if a is String else a as Color
	var cb := _css_colour(b)
	return absf(ca.r - cb.r) < 0.01 and absf(ca.g - cb.g) < 0.01 and absf(ca.b - cb.b) < 0.01 and absf(ca.a - cb.a) < 0.02


static func _css_colour(s: String) -> Color:
	var nums := s.replace("rgba(", "").replace("rgb(", "").replace(")", "").split(",")
	var a := float(nums[3]) if nums.size() > 3 else 1.0
	return Color(float(nums[0]) / 255, float(nums[1]) / 255, float(nums[2]) / 255, a)


## Kept drawing (Screen.block) is only right if a part is drawn again whenever
## anything it shows changes. So: one interface kept alive through a run of
## changes, and after each, a brand-new one laid out from nothing in the same
## state — every element the same, or a signature is missing something.
func test_kept_drawing_never_goes_stale() -> void:
	const Screen := preload("res://ui/screen.gd")
	const Dev := preload("res://dev/dev.gd")
	var dev := Dev.new()
	var s = dev.sim
	s.start_sandbox()
	s.story_on = false
	dev.tick(5)
	var kept := Screen.new()
	kept.attach(s)
	var steps := {
		"start": func(): pass,
		"electrons": func(): s.electrons += 5,
		"H+": func(): s.hplus += 1,
		"swap": func(): s.swap_to(1),
		"hurt": func(): s.player.hp -= 30,
		"level": func(): s.lvl_pool[s.char_now().id] += 1,
		"toast": func(): s.toast("a toast"),
		"another toast": func(): s.toast("another, longer toast"),
		"prompt": func(): s.Story.show_prompt(s, "<b>B</b> &nbsp;&nbsp;<em>bond</em>"),
		"prompt changes": func(): s.Story.show_prompt(s, "<em>somewhere else</em>"),
		"prompt goes": func(): s.Story.hide_prompt(s),
		"bond": func(): s.Gacha.bond(s, s.CMAP.water),
		"unbond": func(): s.unbond(),
		"bond menu": func(): s.Gacha.toggle_bond(s, true),
		"browse": func(): s.Gacha.nav_bond(s, 2),
		"spend": func(): s.electrons = 3,
		"close it": func(): s.Gacha.toggle_bond(s, false),
		"party menu": func(): s.Gacha.toggle_party_menu(s, true),
		"bench one": func(): s.Gacha.party_toggle(s, "wick"),
		"field one": func(): s.Gacha.party_toggle(s, "kohl"),
		"close the party": func(): s.Gacha.toggle_party_menu(s, false),
		"summon": func(): s.Gacha.toggle_summon(s, true),
		"ten": func(): s.Gacha.summon_pull(s, 10),
		"close summon": func(): s.Gacha.toggle_summon(s, false),
		"talking": func(): s.Machinery.say(s, [["oxa", "A line."], ["narr", "And a second one, which is longer than the first was."]]),
		"typed": func(): dev.tick(60),
		"next line": func(): dev.close_dlg(),
		"a new place": func(): dev.warp(2000, 400),
		"boss bar": func(): s.boss_bar.on = true,
		"the title": func(): s.state = "title",
		"the end": func(): s.state = "end",
	}
	for name in steps:
		steps[name].call()
		dev.tick(2)
		kept.paint(0.0)
		kept.paint(1.3)
		var fresh := Screen.new()
		fresh.attach(s)
		fresh.anim = kept.anim.duplicate(true)   # the same animation state, but nothing kept
		fresh.now = kept.now - 1.3                 # and the same clock, after its 1.3s below
		fresh.paint(0.0)
		fresh.paint(1.3)
		var diff := compare(_steady(kept.css.boxes), _plain(_steady(fresh.css.boxes)))
		check(diff.is_empty(), "%s: kept and fresh agree%s" % [name, "" if diff.is_empty() else " — " + ", ".join(diff.slice(0, 4))])
		fresh.free()
	kept.free()


## (boxes keyed for compare(): the moving ring and the blinks left out)
static func _steady(b: Dictionary) -> Dictionary:
	var out := {}
	for k in b:
		if not k in TURNING and not k in BLINKS:
			out[k] = b[k]
	return out


## a fresh screen's boxes, in the shape compare() expects of the prototype's
static func _plain(b: Dictionary) -> Dictionary:
	var out := {}
	for k in b:
		var x: Dictionary = b[k]
		var col: Variant = x.color
		var cs := ""
		if col != null:
			var cc := (Color(col) if col is String and String(col).begins_with("#") else load("res://render/canvas2d.gd").color(col)) as Color
			cs = "rgba(%d, %d, %d, %s)" % [roundi(cc.r * 255), roundi(cc.g * 255), roundi(cc.b * 255), cc.a]
		out[k] = {"x": x.x, "y": x.y, "w": x.w, "h": x.h, "op": x.op, "text": x.text, "color": cs, "font": x.font}
	return out
