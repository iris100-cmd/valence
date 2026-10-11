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
