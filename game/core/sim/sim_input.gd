extends RefCounted
## What the player is asking for this tick, as named actions — never keys.
## The game node fills it from Godot's input map (keyboard, mouse, controller,
## and later touch); tests fill it directly. The simulation can't tell which.
##
## The prototype's K table, as actions:
##   left / right   A D, arrows              held
##   jump           Space W, up arrow        pressed and held (held cuts the jump)
##   down           S, down arrow            held (drop through, climb down)
##   swap_1..4      1-4                      pressed
##   swap_next      Tab Q E                  pressed

var _held := {}
var _pressed := {}


func press(action: String) -> void:
	if not _held.get(action, false):
		_pressed[action] = true
	_held[action] = true


func release(action: String) -> void:
	_held[action] = false


## set an action's state from outside — a held flag and this tick's edge
func set_action(action: String, held: bool, just_pressed: bool) -> void:
	_held[action] = held
	if just_pressed:
		_pressed[action] = true


func held(action: String) -> bool:
	return _held.get(action, false)


func just(action: String) -> bool:
	return _pressed.get(action, false)


## which swap key was pressed this tick, 0-based, or -1
func swap_to() -> int:
	for i in 4:
		if just("swap_%d" % (i + 1)):
			return i
	return -1


## edges last one tick, exactly as the prototype clears `pressed` at the end of step()
func end_tick() -> void:
	_pressed.clear()


func release_all() -> void:
	_held.clear()
	_pressed.clear()
