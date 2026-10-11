extends "res://core/sim/body.gd"
## The player's body and everything the prototype's `player` object carried.
## Fields that belong to later stages (attacks, the flask, carrying a charge)
## are here already so the code that reads them ports unchanged.

var face := 1
var coyote := 0.0
var buffer := 0.0
var hp := 100.0
var maxhp := 100.0
var iframe := 0.0
# attacks — stage 2
var atk := 0.0
var atk_kind := 0
var combo := 0
var combo_win := 0.0
var cd := 0.0
var cd_max := 6.0
var lcd := 0.0
var charge := 0.0
var dash: Variant = null
var slam := false
var guard := 0.0
var flask: Variant = null
var flare: Variant = null
# how it looks
var sq := 1.0
var phase := 0.0
var wobble := 0.0
var trail: Array = []
# what it is
var dead := 0.0
var form := "H"
var form_t := 0.0
var climbing := 0
var air_jumps := 0
var swap_cd := 0.0
var swap_fx := 0.0
# the redox puzzle — stage 3
var carry := 0
var carry_t := 0.0
# fighting
var hit_list: Array = []      # what this swing has already hit — by identity, see Combat.set_has
var st := {}                  # statuses on the player: name → seconds left
var stT := {}                 # their tick clocks
var superfluid := 0.0         # Lume, frozen
var aura_t := 0.0             # ammonia's aura clock


func _init() -> void:
	x = 180.0
	y = 400.0
	w = 22.0
	h = 26.0
