extends RefCounted
## The map editor — F2 or ` — ported in full later in stage 4. For now it
## only opens and closes, so the frame's shape is the prototype's.


static func toggle(s, on: Variant = null) -> void:
	s.editing = (not s.editing) if on == null else bool(on)
	s.sfx("editor_on" if s.editing else "editor_off")


static func input(_s, _dt: float) -> void:
	pass
