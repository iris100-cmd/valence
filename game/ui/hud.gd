extends CanvasLayer
## The dev keys' help — H shows and hides it. Everything the player sees is
## ui/screen.gd now; this is only for whoever is testing the port.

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
