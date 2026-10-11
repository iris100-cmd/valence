extends CanvasLayer
## The HUD that stage 1 needs: the name of a place as you arrive, and toasts.
## Styled from the prototype's CSS (#area, #toast) — same faces, sizes,
## letter-spacing, colours, positions and fade times. Plus, for stage 1 only,
## a status line saying who you're playing and a panel of dev keys.

const Fonts := preload("res://render/fonts.gd")

var help_on := true
var help_lines: Array = []
var status := ""

var _area_name: Label
var _area_sub: Label
var _area_a := 0.0
var _area_shown: Variant = null
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_t := 0.0
var _toast_a := 0.0
var _status: Label
var _help: Label
var _fight: Control       # the boss bar and the interim player panel, drawn by hand


func _ready() -> void:
	layer = 10
	# #area b — Chakra Petch 700, 30px, letter-spacing .34em, #eafdff, a deep shadow
	_area_name = _label(Fonts.face("chakra-700", 30, 0.34), 30, Color("#eafdff"))
	_area_name.label_settings.shadow_color = Color(0, 0, 0, 0.75)
	_area_name.label_settings.shadow_offset = Vector2(0, 3)
	_area_name.label_settings.shadow_size = 10
	# #area span — IBM Plex Sans, 12px, letter-spacing .1em, #cfe3f2
	_area_sub = _label(Fonts.face("plex-sans", 12, 0.1), 12, Color("#cfe3f2"))
	_area_sub.label_settings.shadow_color = Color(0, 0, 0, 0.7)
	_area_sub.label_settings.shadow_offset = Vector2(0, 2)
	_area_sub.label_settings.shadow_size = 6
	for l in [_area_name, _area_sub]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size = Vector2(960, 40)        # widened to the view in _process
		l.modulate.a = 0
		add_child(l)

	# #toast — Chakra Petch 11px, letter-spacing .16em, a dark box with a thin bright edge
	_toast_panel = PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(8 / 255.0, 20 / 255.0, 30 / 255.0, 0.9)
	box.border_color = Color(143 / 255.0, 231 / 255.0, 1.0, 0.4)
	box.set_border_width_all(1)
	box.content_margin_left = 14
	box.content_margin_right = 14
	box.content_margin_top = 5
	box.content_margin_bottom = 5
	_toast_panel.add_theme_stylebox_override("panel", box)
	_toast_label = _label(Fonts.face("chakra-400", 11, 0.16), 11, Color("#eafdff"))
	_toast_panel.add_child(_toast_label)
	_toast_panel.modulate.a = 0
	add_child(_toast_panel)

	_status = _label(Fonts.face("plex-mono-400", 11), 11, Color("#cfe3f2"))
	_status.position = Vector2(14, 514)
	_status.modulate.a = 0.8
	add_child(_status)
	_help = _label(Fonts.face("plex-mono-400", 11), 11, Color("#cfe3f2"))
	_help.position = Vector2(14, 12)
	_help.modulate.a = 0.75
	add_child(_help)

	_fight = Control.new()
	_fight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fight.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fight.draw.connect(_draw_fight)
	add_child(_fight)


func _label(font: Font, size: int, col: Color) -> Label:
	var l := Label.new()
	var s := LabelSettings.new()
	s.font = font
	s.font_size = size
	s.font_color = col
	l.label_settings = s
	return l


func toast(text: String) -> void:
	_toast_label.text = text
	_toast_t = 2.4


## the place whose name should be up, or null; it fades in over .8s and out the same
func show_area(a: Variant) -> void:
	if a != null and a != _area_shown:
		_area_shown = a
		_area_name.text = a.name
		_area_sub.text = String(a.sub).replace("&middot;", "·")


func _process(delta: float) -> void:
	var vw := get_viewport().get_visible_rect().size.x     # 960, or wider on a wider screen
	_area_name.size.x = vw
	_area_sub.size.x = vw
	# the area banner: .8s fade, rising 10px as it comes in
	var want := 1.0 if (_area_shown != null and get_parent().sim.area_now != null) else 0.0
	_area_a = move_toward(_area_a, want, delta / 0.8)
	var rise := 10.0 * (1.0 - _area_a)
	# CSS text-indent .34em: the trailing letter-space would push it left of centre
	_area_name.position = Vector2(30 * 0.34 / 2, 296 + rise)
	_area_sub.position = Vector2(0, 296 + 38 + 8 + rise)
	_area_name.modulate.a = _area_a
	_area_sub.modulate.a = _area_a if _area_sub.text != "" else 0.0

	# the toast: up for 2.4s, .3s fades, 6px of travel
	if _toast_t > 0:
		_toast_t -= delta
	_toast_a = move_toward(_toast_a, 1.0 if _toast_t > 0 else 0.0, delta / 0.3)
	_toast_panel.reset_size()
	_toast_panel.position = Vector2((vw - _toast_panel.size.x) / 2, 222 + 6 * (1 - _toast_a))
	_toast_panel.modulate.a = _toast_a

	_status.text = status
	_help.text = "\n".join(help_lines) if help_on else "H  help"
	_fight.queue_redraw()


# ── talking — INTERIM ─────────────────────────────────────────────────────
# The prototype's #dlg box (speaker badge, name, typed body) is a stage 4
# port; until then the same words, typed at the same pace, in a plain box.

func _draw_dialogue(sim) -> void:
	if not sim.dlg_active or sim.d_line == null:
		return
	var vw := _fight.size.x
	var speakers: Dictionary = sim.Data.tables().SPEAKERS
	var sp: Dictionary = speakers.get(sim.d_line[0], speakers.narr)
	var r := Rect2((vw - 640) / 2, 380, 640, 120)
	_fight.draw_rect(r, Color(3 / 255.0, 6 / 255.0, 12 / 255.0, 0.9))
	_fight.draw_rect(r, Color(sp.color, 0.5), false, 1)
	if sp.name != "":
		_fight.draw_string(Fonts.face("chakra-700", 12, 0.18), r.position + Vector2(18, 24), sp.name,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(sp.color))
	var text: String = String(sim.d_line[1]).left(sim.d_chars)
	var body := Fonts.face("plex-sans", 14, 0.0, 400)
	_fight.draw_multiline_string(body, r.position + Vector2(18, 50), text, HORIZONTAL_ALIGNMENT_LEFT, 604, 14,
		-1, Color("#cfe3f2") if sim.d_line[0] != "narr" else Color("#9fb3c8"))
	if sim.d_done:
		_fight.draw_string(Fonts.face("plex-mono-400", 10), r.position + Vector2(560, 108), "SPACE ▸",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#6f8399"))


# ── the fight ─────────────────────────────────────────────────────────────
# The boss bar is the prototype's (#bossbar: 420 wide, top centre, its name,
# level and subtitle over a 6px track). The panel bottom-left is INTERIM —
# the prototype's element tile, XP bar, move cards and party list are a
# stage 4 port; until then this says the same things plainly.

const BOSS_NAMES := {"ox": ["THE OXIDIZER", "UNPAIRED · SEEKING"], "brine": ["A SHADOWY FIGURE", "STARVING"]}


func _draw_fight() -> void:
	var sim = get_parent().sim
	_draw_dialogue(sim)
	var vw := _fight.size.x
	var b: Variant = sim.boss
	if b != null and not b.dead and not b.get("inert", false):
		var x0 := (vw - 420) / 2
		var nm: Array = BOSS_NAMES.get(b.who, [String(b.who).to_upper(), ""])
		var title := Fonts.face("chakra-400", 11, 0.22)
		var sub := Fonts.face("plex-mono-400", 9, 0.12)
		_fight.draw_string(title, Vector2(x0, 26), nm[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#ffb4c1"))
		var lv := "Lv %d" % b.lvl
		var tw := title.get_string_size(nm[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		_fight.draw_rect(Rect2(x0 + tw + 8, 15, sub.get_string_size(lv, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 12, 14), Color("#ffb4c1", 0.75), false, 1)
		_fight.draw_string(sub, Vector2(x0 + tw + 14, 26), lv, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#ffb4c1", 0.75))
		_fight.draw_string(sub, Vector2(x0, 26), nm[1], HORIZONTAL_ALIGNMENT_RIGHT, 420, 9, Color("#8a6a86"))
		_fight.draw_rect(Rect2(x0, 32, 420, 6), Color(180 / 255.0, 92 / 255.0, 1.0, 0.14))
		_fight.draw_rect(Rect2(x0, 32, 420, 6), Color(1.0, 77 / 255.0, 109 / 255.0, 0.32), false, 1)
		var k: float = clampf(b.hp / b.maxhp, 0, 1)
		var g := Gradient.new()
		g.set_color(0, Color("#ff4d6d"))
		g.set_color(1, Color("#b45cff"))
		var steps := 24
		for i in steps:
			var w := 420.0 * k / steps
			_fight.draw_rect(Rect2(x0 + i * w, 33, w + 0.5, 4), g.sample(float(i) / steps))

	# interim player panel
	var p = sim.player
	var ch: Dictionary = sim.char_now()
	var mono := Fonts.face("plex-mono-400", 11)
	var head := Fonts.face("chakra-700", 13, 0.12)
	var y0 := _fight.size.y - 78
	var hp_k: float = clampf(p.hp / p.maxhp, 0, 1)
	_fight.draw_rect(Rect2(10, y0 - 8, 300, 62), Color(8 / 255.0, 20 / 255.0, 30 / 255.0, 0.72))
	_fight.draw_string(head, Vector2(18, y0 + 8), "%s  %s   Lv %d" % [ch.sym, ch.name, sim.lvl_of(ch.id)], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(ch.color))
	_fight.draw_rect(Rect2(18, y0 + 14, 180, 7), Color(1, 1, 1, 0.12))
	_fight.draw_rect(Rect2(18, y0 + 14, 180 * hp_k, 7), Color("#ff4d6d").lerp(Color(ch.color), hp_k))
	_fight.draw_string(mono, Vector2(204, y0 + 22), "%d / %d" % [int(ceil(p.hp)), int(p.maxhp)], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#cfe3f2"))
	var cd_k: float = 1.0 - (p.cd / p.cd_max if p.cd_max > 0 else 0.0)
	_fight.draw_string(mono, Vector2(18, y0 + 36), ch.heavyName, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#cfe3f2", 0.8))
	_fight.draw_rect(Rect2(120, y0 + 30, 78, 4), Color(1, 1, 1, 0.12))
	_fight.draw_rect(Rect2(120, y0 + 30, 78 * cd_k, 4), Color("#8fe7ff") if cd_k >= 1 else Color("#8fe7ff", 0.5))
	_fight.draw_string(mono, Vector2(204, y0 + 36), "e⁻ %d   H⁺ %d" % [sim.electrons, sim.hplus], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#8fe7ff"))
	var x := 18.0
	for id in sim.party:
		var c: Dictionary = sim.CHARS[id]
		var k2: float = clampf(sim.hp_pool[id] / sim.max_hp_of(id), 0, 1)
		_fight.draw_rect(Rect2(x, y0 + 44, 66, 4), Color(1, 1, 1, 0.12))
		_fight.draw_rect(Rect2(x, y0 + 44, 66 * k2, 4), Color(c.color, 0.9 if id == ch.id else 0.5))
		x += 72
