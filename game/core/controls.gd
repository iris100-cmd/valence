extends RefCounted
## Every control is a named action, never a raw key — so touch, later, is just
## one more way to press the same actions, and a controller already is.
##
## The prototype's K table, plus a controller layout:
##   left / right   A D, arrows                 d-pad, left stick
##   jump           Space W, up arrow           A (south)
##   down           S, down arrow               d-pad down, left stick down
##   light          left click, J Z             X (west)        — stage 2
##   heavy          right click, K X            Y (north)       — stage 2
##   swap_1..4      1-4
##   swap_next      Tab Q                       right shoulder   (E was here too — see below)
##   party P · summon G · bond B · talk E · map N · mute M · editor ` F2   — later stages
##
## Stage 1's dev keys sit alongside: [ ] lineup, B water, T / shift-T places, H help.

const ACTIONS := {
	"left": [KEY_A, KEY_LEFT, ["pad", JOY_BUTTON_DPAD_LEFT], ["axis", JOY_AXIS_LEFT_X, -1.0]],
	"right": [KEY_D, KEY_RIGHT, ["pad", JOY_BUTTON_DPAD_RIGHT], ["axis", JOY_AXIS_LEFT_X, 1.0]],
	"jump": [KEY_SPACE, KEY_W, KEY_UP, ["pad", JOY_BUTTON_A]],
	"down": [KEY_S, KEY_DOWN, ["pad", JOY_BUTTON_DPAD_DOWN], ["axis", JOY_AXIS_LEFT_Y, 1.0]],
	"light": [KEY_J, KEY_Z, ["mouse", MOUSE_BUTTON_LEFT], ["pad", JOY_BUTTON_X]],
	"heavy": [KEY_K, KEY_X, ["mouse", MOUSE_BUTTON_RIGHT], ["pad", JOY_BUTTON_Y]],
	"swap_1": [KEY_1],
	"swap_2": [KEY_2],
	"swap_3": [KEY_3],
	"swap_4": [KEY_4],
	# AMENDMENT — E is "use", not also "swap". The prototype read E as both
	# (K.swapNext was Tab, Q or E), and the swap came first: Oxa pressing E at
	# a tap with Wick in the party became Wick and put a PLUS in. The parity
	# tests still press both, as the prototype's key did (tests/lib/scenarios.gd).
	"swap_next": [KEY_TAB, KEY_Q, ["pad", JOY_BUTTON_RIGHT_SHOULDER]],
	"bond": [KEY_B, ["pad", JOY_BUTTON_B]],
	"party": [KEY_P, ["pad", JOY_BUTTON_LEFT_SHOULDER]],
	"summon": [KEY_G, ["pad", JOY_BUTTON_START]],
	# the prototype had no controller; these are the usual places for "use" and "map"
	"talk": [KEY_E, ["pad", JOY_BUTTON_DPAD_UP]],
	"map": [KEY_N, ["pad", JOY_BUTTON_BACK]],
	"mute": [KEY_M],
	"editor": [KEY_QUOTELEFT, KEY_F2],
	"confirm": [KEY_ENTER, KEY_SPACE, ["pad", JOY_BUTTON_A]],
	"cancel": [KEY_ESCAPE, ["pad", JOY_BUTTON_B]],
	# the map editor's own (core/sim/editor.gd): the prototype read the keys
	# themselves while it was open — W pans up where Space would jump, the
	# digits pick brushes, [ ] the grid, and only the mouse draws (not J)
	"ed_up": [KEY_W, KEY_UP],
	"ed_1": [KEY_1],
	"ed_2": [KEY_2],
	"ed_3": [KEY_3],
	"ed_4": [KEY_4],
	"ed_5": [KEY_5],
	"ed_6": [KEY_6],
	"ed_7": [KEY_7],
	"ed_8": [KEY_8],
	"ed_grid_down": [KEY_BRACKETLEFT],
	"ed_grid_up": [KEY_BRACKETRIGHT],
	"ed_draw": [["mouse", MOUSE_BUTTON_LEFT]],
	"ed_erase": [["mouse", MOUSE_BUTTON_RIGHT]],
	# dev keys, until the story, menus and HUD arrive
	"dev_radical": [KEY_R],
	"dev_drifter": [KEY_F],
	"dev_oxidizer": [KEY_O],
	"dev_brine": [KEY_I],
	"dev_clear": [KEY_C],
	"dev_lvl_up": [KEY_EQUAL],
	"dev_lvl_down": [KEY_MINUS],
	"dev_god": [KEY_V],
	"dev_memory": [KEY_Y],
	"dev_lineup_prev": [KEY_BRACKETLEFT],
	"dev_lineup_next": [KEY_BRACKETRIGHT],
	"dev_place": [KEY_T],
	"dev_help": [KEY_H],
	"dev_look": [KEY_L],
	"dev_pixels": [KEY_U],
}

## the actions the simulation reads each tick (light and heavy, and the
## editor's draw and erase, are read separately in main.gd, for the
## trackpad's ctrl+click)
const SIM_ACTIONS := ["left", "right", "jump", "down", "swap_1", "swap_2", "swap_3", "swap_4", "swap_next",
	"talk", "map", "confirm", "bond", "party", "summon", "cancel", "mute", "editor",
	"ed_up", "ed_1", "ed_2", "ed_3", "ed_4", "ed_5", "ed_6", "ed_7", "ed_8", "ed_grid_down", "ed_grid_up"]


static func install() -> void:
	for action in ACTIONS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.35)
		for b in ACTIONS[action]:
			InputMap.action_add_event(action, _event(b))


static func _event(b: Variant) -> InputEvent:
	if b is int:
		var k := InputEventKey.new()
		k.physical_keycode = b
		return k
	match b[0]:
		"pad":
			var j := InputEventJoypadButton.new()
			j.button_index = b[1]
			return j
		"axis":
			var m := InputEventJoypadMotion.new()
			m.axis = b[1]
			m.axis_value = b[2]
			return m
		_:
			var mb := InputEventMouseButton.new()
			mb.button_index = b[1]
			return mb
