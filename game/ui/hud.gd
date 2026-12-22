extends CanvasLayer
## The dev keys' help — H shows and hides it — and the teleport list, T.
## Everything the player sees is ui/screen.gd now; this is only for whoever
## is testing the port.

const Fonts := preload("res://render/fonts.gd")

var help_on := false
var help_lines: Array = []
var _help: Label


func _ready() -> void:
	layer = 20
	_help = Label.new()
	var st := LabelSettings.new()
	st.font = Fonts.face("plex-mono-400", 11)
	st.font_size = 11
	st.font_color = Color("#cfe3f2")
	st.outline_size = 3
	st.outline_color = Color(0, 0, 0, 0.8)
	_help.label_settings = st
	_help.position = Vector2(14, 150)
	add_child(_help)


func _process(_delta: float) -> void:
	_help.visible = help_on
	_help.text = "\n".join(help_lines)


# ── the teleport list ─────────────────────────────────────────────────────
# Every named place, and the two boss fights, as buttons: click one, or move
# with the arrow keys and press Enter. It opens on the place after the last
# one you went to, so T then Enter steps through the world in order. While
# it's open the game waits (main.gd doesn't step it).

var places_open := false
var _places: Control


## `list` is [{label, go: Callable}]; `start` the entry to have chosen
func open_places(list: Array, start: int) -> void:
	close_places()
	places_open = true
	var panel := PanelContainer.new()
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.03, 0.06, 0.1, 0.92)
	bg.border_color = Color("#4fd6e0")
	bg.set_border_width_all(1)
	bg.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", bg)
	var box := VBoxContainer.new()
	var title := Label.new()
	title.text = "GO TO   (click, or arrows + Enter; T or Esc to close)"
	title.add_theme_font_override("font", Fonts.face("plex-mono-400", 11))
	title.add_theme_font_size_override("font_size", 11)
	title.add_theme_color_override("font_color", Color("#8fe7ff"))
	box.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 4)
	box.add_child(grid)
	var buttons: Array = []
	for e in list:
		var b := Button.new()
		b.text = e.label
		b.focus_mode = Control.FOCUS_ALL
		b.add_theme_font_override("font", Fonts.face("chakra-600", 12))
		b.add_theme_font_size_override("font_size", 12)
		b.custom_minimum_size = Vector2(196, 26)
		var go: Callable = e.go
		b.pressed.connect(func():
			close_places()
			go.call())
		grid.add_child(b)
		buttons.append(b)
	panel.add_child(box)
	add_child(panel)
	panel.position = Vector2(480 - 312, 70)
	_places = panel
	if not buttons.is_empty():
		buttons[clampi(start, 0, buttons.size() - 1)].grab_focus()


## Enter on the list: go where the focus is (the game's own confirm key, so it
## works however the key arrives)
func choose_focused() -> void:
	if _places == null:
		return
	var f := get_viewport().gui_get_focus_owner()
	if f is Button and _places.is_ancestor_of(f):
		(f as Button).pressed.emit()


func close_places() -> void:
	places_open = false
	if _places != null:
		_places.queue_free()
		_places = null
