extends RefCounted
## Every sound in the game, as the prototype's tiny synth made it.
##
## The simulation never plays anything: it says what happened by name
## (`s.sfx("jump")`) and whoever is listening decides what that sounds like.
## This table is the decision — each name is the exact blip() and noise()
## calls the prototype made at that spot, argument for argument, in the order
## it made them:
##
##   ["blip", freq, dur, type, vol, slide]   an oscillator, its pitch sliding
##                                           to `slide` (exponentially) over
##                                           `dur`; no slide, no slide
##   ["noise", dur, vol]                     white noise through a 1400Hz
##                                           low-pass, fading out linearly
##
## A blip is written with only the arguments the prototype passed, because
## the parity runs compare the calls as they were made (the prototype's
## missing slide and the port's missing slide must both be missing).
##
## The prototype's sounds are held to the port's by scenario: reference/
## combat.js, machinery.js and story.js log every blip() and noise() the
## prototype makes against the tick it made it on, and tests/lib/
## scenarios.gd expands the port's names through this table and compares.
## So a sound in the wrong place, a missing one, or one with the wrong pitch
## names the tick it went wrong on.
##
## A few sounds carry a number — "ding:3", "deposit_crack:2", "warn:0.9" —
## because the prototype worked the pitch or the length out on the spot.

const T := {
	# the prototype's SFX table
	"jump": [["blip", 520, .12, "square", .05, 780]],
	"slash": [["noise", .09, .05], ["blip", 880, .07, "sawtooth", .04, 420]],
	"hit": [["noise", .07, .12], ["blip", 180, .09, "square", .07, 80]],
	"kill": [["noise", .22, .14], ["blip", 300, .3, "sawtooth", .07, 60]],
	"pick": [["blip", 1180, .07, "sine", .05, 1600]],
	"hurt": [["blip", 150, .26, "sawtooth", .1, 60], ["noise", .14, .1]],
	"flare": [["blip", 90, .5, "sawtooth", .12, 900], ["noise", .4, .16]],
	"gate": [["noise", .5, .18], ["blip", 70, .6, "square", .1, 40]],
	"boss": [["blip", 60, .9, "sawtooth", .12, 130]],
	"type": [["blip", 1500, .012, "square", .012]],

	# the party
	"level_up": [["blip", 560, .16, "sine", .07, 900]],
	"level_up2": [["blip", 840, .24, "sine", .07, 1300]],     # 120ms later
	"swap": [["blip", 520, .16, "sine", .06, 880]],
	"heal": [["blip", 1300, .14, "sine", .04, 1900]],
	"pulse_heal": [["blip", 1300, .12, "sine", .035, 1900]],
	"redirect": [["blip", 200, .18, "square", .05, 110]],
	"stand_in": [["blip", 190, .45, "sawtooth", .09, 540]],
	"bond": [["blip", 150, .7, "sawtooth", .1, 1100], ["noise", .6, .16]],
	"unbond": [["blip", 600, .35, "sine", .06, 180]],

	# moving
	"drop": [["blip", 240, .1, "sine", .03, 160]],
	"air_jump": [["blip", 660, .13, "square", .05, 980]],
	"slip": [["blip", 220, .16, "sine", .035, 150]],
	"area": [["blip", 300, .5, "sine", .05, 520]],
	"hold_bump": [["blip", 190, .09, "sine", .028, 150]],

	# the class verbs
	"backstab": [["blip", 1500, .12, "square", .06, 420]],
	"bolt": [["blip", 880, .1, "sine", .045, 1500]],
	"pop": [["blip", 760, .07, "sine", .035, 300]],
	"jab": [["noise", .09, .05], ["blip", 880, .07, "sawtooth", .04, 420], ["blip", 1250, .05, "square", .03, 700]],
	"shove": [["noise", .09, .05], ["blip", 880, .07, "sawtooth", .04, 420], ["blip", 170, .16, "square", .055, 90]],
	"pulse": [["blip", 620, .16, "sine", .04, 1050]],
	"wave": [["blip", 260, .45, "sawtooth", .08, 900], ["noise", .35, .1]],
	"charge": [["blip", 120, .38, "sawtooth", .06, 620]],
	"dash": [["blip", 340, .3, "sawtooth", .08, 1400], ["noise", .24, .1]],
	"slam": [["blip", 140, .35, "square", .07, 60]],
	"slam_land": [["noise", .6, .2], ["blip", 60, .5, "square", .12, 34]],
	"daggers": [["blip", 1400, .16, "square", .06, 300]],
	"flask": [["noise", .5, .16], ["blip", 90, .7, "sawtooth", .09, 260]],
	"ion": [["blip", 760, .22, "sine", .07, 1240]],
	"updraft": [["blip", 420, .5, "sine", .08, 1500], ["noise", .3, .07]],
	"combust": [["blip", 90, .7, "sawtooth", .11, 340], ["noise", .55, .15]],
	"unreact": [["blip", 180, .08, "sine", .025, 120]],

	# the characters' own light and heavy moves
	"o2_ball": [["blip", 420, .16, "sine", .05, 180]],
	"settle": [["blip", 760, .14, "sine", .04, 1240]],
	"sign_flash": [["blip", 1500, .12, "sawtooth", .05, 500]],
	"wrench": [["blip", 300, .1, "square", .045, 170]],
	"charge_arc": [["blip", 1700, .09, "square", .04, 600]],
	"vanish": [["blip", 340, .3, "sawtooth", .08, 1400], ["noise", .24, .1]],
	"ozone": [["blip", 200, .5, "sine", .06, 520], ["noise", .4, .08]],
	"stabilise": [["blip", 300, .7, "sine", .07, 1500]],
	"strong_bonds": [["blip", 150, .6, "square", .07, 420]],
	"flake_off": [["noise", .5, .14], ["blip", 110, .6, "sawtooth", .08, 300]],
	"look_at_me": [["blip", 900, .5, "sawtooth", .08, 2200], ["noise", .3, .1]],
	"flask_open": [["blip", 180, .2, "sine", .04, 420]],
	"silence": [["blip", 80, .9, "sine", .07, 60]],
	"runaway": [["blip", 220, .35, "sine", .05, 120]],
	"runaway_arm": [["noise", .4, .12]],

	# the bosses
	"boss_charge": [["blip", 200, .66, "sawtooth", .05, 520]],
	"boss_pulse": [["blip", 320, .78, "sine", .05, 90]],
	"pulse_go": [["blip", 70, .5, "sawtooth", .1, 40]],
	"boss_spawn": [["blip", 240, .3, "square", .06, 700]],
	"brine_lunge": [["blip", 240, .5, "sawtooth", .05, 640]],
	"brine_siphon": [["blip", 180, .8, "sine", .05, 700]],
	"brine_shards": [["blip", 420, .3, "square", .05, 900]],
	"electron_loss": [["blip", 620, .1, "sine", .04, 300]],
	"warn_fire": [["noise", .45, .16], ["blip", 90, .55, "sawtooth", .11, 40]],

	# the world's machinery
	"cutter": [["blip", 1200, .14, "sawtooth", .035, 300]],
	"deposit_break": [["noise", .3, .09], ["blip", 180, .4, "sine", .07, 900]],
	"node_first": [["blip", 300, .5, "sine", .07, 900], ["blip", 600, .4, "sine", .05, 1200]],
	"node": [["blip", 420, .5, "sine", .07, 760], ["blip", 600, .4, "sine", .05, 1200]],
	"tap_take": [["blip", 300, .22, "sine", .06, 640]],
	"tap_give": [["blip", 520, .22, "sine", .06, 240]],
	"coil": [["blip", 180, .3, "square", .06, 720]],
	"slipped": [["blip", 160, .2, "sine", .04, 80]],
	"crumble": [["blip", 150, .32, "square", .05, 60], ["noise", .26, .07]],
	"terminal": [["blip", 700, .1, "sine", .04, 900]],
	"memory_end": [["blip", 90, .7, "sine", .05, 40]],
	"alarm": [["blip", 760, .22, "square", .045, 520]],
	"alarm2": [["blip", 560, .22, "square", .04, 400]],        # 190ms later, if still remembering

	# the story
	"npc_talk": [["blip", 620, .1, "sine", .05, 820]],
	"kess": [["blip", 300, 1.4, "sine", .07, 110]],
	"finish": [["blip", 440, 1.2, "sine", .07, 880]],
	"start": [["blip", 330, .3, "sine", .06, 660]],
	"map_open": [["blip", 560, .12, "sine", .045, 760]],
	"map_close": [["blip", 300, .12, "sine", .045, 200]],

	# the gacha and the menus
	"gacha_start": [["blip", 180, .5, "sine", .06, 90]],
	"gacha_flash": [["blip", 220, .8, "sawtooth", .1, 1400], ["noise", .5, .14]],
	"gacha_rare": [["blip", 520, 1.1, "sine", .09, 1600]],
	"gacha_done": [["blip", 520, .2, "sine", .06, 780]],
	"summon_open": [["blip", 460, .13, "sine", .05]],
	"menu_close": [["blip", 340, .1, "sine", .04]],
	"pull10": [["blip", 200, .8, "sawtooth", .1, 1500], ["noise", .55, .15]],
	"pull10_rare": [["blip", 560, 1.1, "sine", .08, 1700]],
	"menu_nav": [["blip", 520, .08, "sine", .04]],
	"bond_open": [["blip", 420, .12, "sine", .05]],
	"nope": [["blip", 130, .2, "square", .05]],
	"party_open": [["blip", 440, .13, "sine", .05]],
	"party_move": [["blip", 560, .1, "sine", .05]],
	"party_bench": [["blip", 300, .12, "sine", .05]],
	"party_field": [["blip", 680, .12, "sine", .05, 940]],
	"nope_party": [["blip", 150, .16, "square", .05]],

	# the level editor
	"editor_on": [["blip", 620, .12, "sine", .05]],
	"editor_off": [["blip", 320, .12, "sine", .05]],
	"ed_place": [["blip", 520, .08, "sine", .04, 700]],         # a new piece
	"ed_unplace": [["blip", 200, .1, "square", .04, 90]],       # one of yours taken away
	"ed_unerase": [["blip", 560, .1, "sine", .04, 760]],        # an erased piece of the world put back
	"ed_erase": [["blip", 180, .12, "square", .05, 80]],        # a piece of the world rubbed out
}


## the synth calls a name stands for (an unknown name is silent, and says so
## to a test through has())
static func calls(name: String) -> Array:
	var i := name.find(":")
	if i < 0:
		return T.get(name, [])
	var n := float(name.substr(i + 1))
	match name.left(i):
		"ding":                          # each electron as it settles, a step up
			return [["blip", 680 + n * 46, .08, "sine", .045]]
		"deposit_crack":                 # higher with every crack
			return [["blip", 520 + n * 90, .1, "square", .05, 260]]
		"warn":                          # a hum as long as the warning
			return [["blip", 150, n, "sine", .04, 460]]
	return []


static func has(name: String) -> bool:
	return not calls(name).is_empty()
