extends RefCounted
## The painted look: the art direction taken from the Pinterest board "游戏"
## (pinterest.com/irisxie100), decided 2026-12-21. Everything here is data;
## the drawing that uses it is render/paint/people.gd and atmosphere.gd.
##
## Off by default. The prototype's look is what milestone 1 is measured
## against, pixel for pixel (tools/shots.js, test_ui), so the painted look is
## a switch beside it, never a replacement of it: View.look picks one, and
## the dev key L flips it in play.
##
## What the board asked for, and where it lands:
##   - painted, flat-shaped places in deep colour, lit from inside: the
##     glowing-mushroom cave (the Silent Cave), sunlit forests with shafts of
##     light (the road and Firstlight), a green laboratory of tanks (the
##     Ionworks), flooded marble under glass (the Sink, one day)
##   - the cast as people: anime-proportioned, flat colour with one shadow
##     tone, each element worn as a colour, a weapon and a ring of electrons
##
## The world is recoloured, not redrawn: COLOURS maps each colour the
## prototype's scenery and palette use to the board's, and Canvas2D draws any
## colour in the map as the map says (by rgb; alpha is kept). Then each area
## is graded - a full-screen colour multiplied over it, the way a painter
## glazes a scene - and its lights are added back on top, so the glow reads.


## the prototype's colour → the board's
const COLOURS := {
	# the cave: deep blue-teal dark, stalactites lit teal
	"#17100c": "#04131b",   # void
	"#241a13": "#0b2a36",   # rock, the near roof band
	"#2e2118": "#12394a",   # rockLite, stalDark, the far band
	"#7a5c3a": "#2f7c8c",   # stalLite
	"#5c4429": "#1d5866",   # stalMid
	# the ground: sunlit yellow-greens over cool dark earth
	"#58b83c": "#b9e05a",   # grassTop
	"#418f2b": "#5fae3d",   # grass
	"#2f6b21": "#2e7442",   # grassDk
	"#6b4a2a": "#4b3428",   # soil
	"#553a20": "#36261f",   # soilDk
	"#7fc8e8": "#5fd6ec",   # water
	# outside: a pale green haze, hills fading into it
	"#8fc6e6": "#cde9dc",   # sky
	"#4e9e57": "#8cc39a",   # hillFar
	"#3d8a44": "#5ea463",   # hillNear
	# stone, cooler
	"#5c5c66": "#5f6876",
	"#3f3f48": "#3c4452",
	"#80808d": "#93a0ad",
	# the Ionworks: the green laboratory
	"#2b3340": "#1c2c2a",   # shell
	"#1e2530": "#13201f",   # shellDk
	"#3d4757": "#2a3f3a",   # shellLt
	"#55647a": "#4d7a68",   # trim
	"#4a5462": "#3d5049",   # dead
	# Firstlight: the autumn village on the board - cream walls, red roofs
	"#6d5138": "#f0dbb6",   # walls
	"#5c4430": "#e2c79c",
	"#8a6a42": "#c9542f",   # roofs
	"#74563a": "#a8452a",
	"#3a2716": "#5a3420",   # doors
	"#4a331e": "#5a3a20",   # lantern posts
	# the lights, brighter
	"#7fe8d8": "#6ff6ff",   # the caps
	"#4fd6e0": "#57f0ff",   # crystals, pods
}

## each area's glaze, multiplied over everything drawn: the cave cool, the
## open air warm, the Ionworks green
const GRADE_CAVE := "#86bccb"
const GRADE_CAVE_FLOOR := "#3c6878"
const GRADE_OUT := "#fff1d8"
const GRADE_WORKS := "#a9d8bf"
const GRADE_TOWN := "#ffe2b6"    # Firstlight's autumn afternoon

## Firstlight's trees: the back of the crown, its middle, its sunlit side
const AUTUMN := ["#a8401f", "#e07a2c", "#f6c04a"]


## The cast as people, in the board's "character art style" section's way
## (Cookie Run Kingdom: big heads, big eyes, tinted outlines, hair in curls,
## an ornament for what they are). Each design is the element first: its
## colours (from its own atom's), its weight (Kohl and Aurum broad, Wick and
## Lume slight), and what its class carries. Aqua is from the board's "aqua"
## section. A first pass, to be argued with.
##   hair: curly | spiky | long | soft | short | swept | wavy | bob | flowing
##   weapon: sword | daggers | staff | orb | shield | flask | rapier | greatsword | hook
##   ornament: shell | flame | cloud | halo | lattice | crown | star
##   extra: scarf | cape | hood | armour | spots (any of them)
const PEOPLE := {
	# H. The one who has to remember. From his own section of the board: soft
	# blue curls with a seashell in them, water on his skin, and a scarf of
	# water like the Sea Fairy's - light, as the lightest thing there is
	"aqua": {"size": 1.0, "skin": "#f7e1d2", "hair": "#9fd8f2", "hair_dk": "#5aa6d4", "hair_hi": "#e4f7ff",
		"eyes": "#3fb8d8", "line": "#24506e", "top": "#f2fbff", "top_dk": "#c4e2ee", "trim": "#5fbede",
		"legs": "#35587a", "boots": "#3c4f66", "accent": "#8fe7ff", "metal": "#d6f6ff", "hair_style": "curly",
		"coat": 4.0, "weapon": "sword", "ornament": "shell", "extra": ["scarf", "spots"], "scarf_water": true},
	# H. Born in Firstlight; young, fast, a menace: amber, spiky, a flame on
	# his head (hydrogen burns), two knives
	"wick": {"size": 0.92, "skin": "#f4d3b2", "hair": "#ffb347", "hair_dk": "#d9782a", "hair_hi": "#ffe2a6",
		"eyes": "#d0701e", "line": "#6e330e", "top": "#fff0d2", "top_dk": "#e8c79a", "trim": "#d97b28",
		"legs": "#5a3e2a", "boots": "#5a3a22", "accent": "#ffc46b", "metal": "#ffe2b0", "hair_style": "spiky",
		"coat": 0.0, "weapon": "daggers", "ornament": "flame", "extra": ["scarf"]},
	# O. Slow, heavy, hits like weather: long teal hair, a storm cloud on her
	# head, a long coat, a staff
	"oxa": {"size": 1.04, "skin": "#ecc8ab", "hair": "#5fe0c8", "hair_dk": "#1c8b83", "hair_hi": "#c8fff2",
		"eyes": "#178a7e", "line": "#0d4442", "top": "#1f5d63", "top_dk": "#163f45", "trim": "#c8fff2",
		"legs": "#173338", "boots": "#22302f", "accent": "#5fe0c8", "metal": "#c8fff2", "hair_style": "long",
		"coat": 10.0, "weapon": "staff", "ornament": "cloud", "extra": []},
	# He. Noble; bonds with nothing; glides: lavender, soft, a halo, a cape, a lamp
	"lume": {"size": 0.95, "skin": "#f5e0d2", "hair": "#e2d2ff", "hair_dk": "#9a7ad8", "hair_hi": "#f8f2ff",
		"eyes": "#7a56c4", "line": "#45307a", "top": "#f4ecff", "top_dk": "#cdbdea", "trim": "#6f4bb8",
		"legs": "#3c3354", "boots": "#2e2840", "accent": "#c9a9ff", "metal": "#f4ecff", "hair_style": "soft",
		"coat": 3.0, "weapon": "orb", "ornament": "halo", "extra": ["cape"]},
	# C. Four bonds; immovable; comes down hard: broad, slate, a lattice
	# shield and a diamond in his hair
	"kohl": {"size": 1.1, "skin": "#ddb99b", "hair": "#4a5a6c", "hair_dk": "#2a3542", "hair_hi": "#8ea2b6",
		"eyes": "#4c6a86", "line": "#18212c", "top": "#5a6e84", "top_dk": "#37485a", "trim": "#c8d8e6",
		"legs": "#2a3440", "boots": "#1d242c", "accent": "#9fb3c8", "metal": "#c8d8e6", "hair_style": "short",
		"coat": 2.0, "weapon": "shield", "ornament": "lattice", "extra": ["armour"]},
	# Fe. Where fusion stops: rust and iron, hooded, a hooked blade
	"rust": {"size": 1.04, "skin": "#e2bb9a", "hair": "#d98a5c", "hair_dk": "#7a3f22", "hair_hi": "#f2b48c",
		"eyes": "#a0522d", "line": "#3a1c0e", "top": "#6b574f", "top_dk": "#45362f", "trim": "#d98a5c",
		"legs": "#33292a", "boots": "#2a1f1c", "accent": "#d98a5c", "metal": "#c2bab4", "hair_style": "swept",
		"coat": 6.0, "weapon": "hook", "ornament": "", "extra": ["hood"]},
	# Ne. Noble, and loud about it; glides: neon pink, a star, a white coat, a rapier
	"vesper": {"size": 0.97, "skin": "#f7e0d2", "hair": "#ff8fe0", "hair_dk": "#c0358f", "hair_hi": "#ffd6f4",
		"eyes": "#d12f9c", "line": "#5e0f48", "top": "#fbf3f9", "top_dk": "#e2c6d9", "trim": "#ff6bd6",
		"legs": "#2f2235", "boots": "#3a2440", "accent": "#ff6bd6", "metal": "#ffe0f6", "hair_style": "wavy",
		"coat": 7.0, "weapon": "rapier", "ornament": "star", "extra": ["cape"]},
	# Na. Out of the Alkali Kingdom; don't put him in water: butter-gold, a
	# flask, an alchemist's coat
	"tallow": {"size": 0.98, "skin": "#f3d6ba", "hair": "#ffe2a8", "hair_dk": "#c48a2c", "hair_hi": "#fff4d8",
		"eyes": "#a8701c", "line": "#5a3a10", "top": "#7a5a2e", "top_dk": "#5a4020", "trim": "#ffd08a",
		"legs": "#3a2e22", "boots": "#2e2218", "accent": "#ffd08a", "metal": "#ffd08a", "hair_style": "bob",
		"coat": 4.0, "weapon": "flask", "ornament": "", "extra": []},
	# Li. Wanted in the Alkali Kingdom; takes electrons off whoever has too
	# many: pale blue, hooded, light on her feet
	"corri": {"size": 0.94, "skin": "#f6e0d0", "hair": "#d8f0ff", "hair_dk": "#7aa8cc", "hair_hi": "#f4fbff",
		"eyes": "#3d78a8", "line": "#16283e", "top": "#2c4560", "top_dk": "#1e3247", "trim": "#bfe6ff",
		"legs": "#1f2a38", "boots": "#18202a", "accent": "#bfe6ff", "metal": "#e6f6ff", "hair_style": "bob",
		"coat": 6.0, "weapon": "hook", "ornament": "", "extra": ["hood"]},
	# Au. Does not tarnish, corrode, or hurry: gold curls, a crown, armour,
	# the longest blade
	"aurum": {"size": 1.08, "skin": "#f2d4b6", "hair": "#ffe08a", "hair_dk": "#c8962a", "hair_hi": "#fff6d0",
		"eyes": "#b8860b", "line": "#5e3e00", "top": "#fff2c2", "top_dk": "#e0c27a", "trim": "#8a5c00",
		"legs": "#4a3a1a", "boots": "#3a2c12", "accent": "#ffc542", "metal": "#ffd97a", "hair_style": "flowing",
		"coat": 8.0, "weapon": "greatsword", "ornament": "crown", "extra": ["armour", "cape"]},
}
