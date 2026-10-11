extends Node2D
## Placeholder until stage 1 puts the world here. It exists so the project
## runs and exports from day one, which is the first thing stage 5 needs.

const BG := Color("#03060c")
const INK := Color("#8fe7ff")


func _draw() -> void:
	draw_rect(Rect2(0, 0, 960, 540), BG)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(0, 250), "VALENCE", HORIZONTAL_ALIGNMENT_CENTER, 960, 48, INK)
	draw_string(font, Vector2(0, 300), "the Godot port — stage 0", HORIZONTAL_ALIGNMENT_CENTER, 960, 18, INK.darkened(0.35))
