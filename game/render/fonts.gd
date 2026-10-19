extends RefCounted
## The prototype's three faces — Chakra Petch for titles, IBM Plex Sans for
## prose, IBM Plex Mono for numbers — bundled under the Open Font License
## (game/fonts/OFL-*.txt). Same faces, same weights, same letter-spacing.

static var _cache := {}

const FILES := {
	"chakra-400": "res://fonts/ChakraPetch-Regular.ttf",
	"chakra-600": "res://fonts/ChakraPetch-SemiBold.ttf",
	"chakra-700": "res://fonts/ChakraPetch-Bold.ttf",
	"plex-sans": "res://fonts/IBMPlexSans-Variable.ttf",
	"plex-mono-400": "res://fonts/IBMPlexMono-Regular.ttf",
	"plex-mono-600": "res://fonts/IBMPlexMono-SemiBold.ttf",
}


## a face at a size, with CSS-style letter-spacing in em. `italic` slants it
## the way the browser does when a page asks for italic and has no italic
## face (the prototype loads none): a quarter of the height, leaning right.
static func face(name: String, size: float, spacing_em := 0.0, weight := 400, italic := false) -> Font:
	var key := "%s|%s|%s|%s|%s" % [name, size, spacing_em, weight, italic]
	if _cache.has(key):
		return _cache[key]
	var base: Font = ResourceLoader.load(FILES[name]) if ResourceLoader.exists(FILES[name]) else null
	if base == null:
		base = ThemeDB.fallback_font
	elif base is FontFile:
		# drawn the way the prototype's browser draws them: no hinting to snap
		# stems to the pixel grid, and glyphs placed to a quarter pixel
		var ff: FontFile = base
		ff.hinting = TextServer.HINTING_NONE
		ff.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_ONE_QUARTER
	var v := FontVariation.new()
	v.base_font = base
	v.spacing_glyph = int(round(spacing_em * size))
	if name == "plex-sans":
		v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	# (italic: ui/css.gd slants each glyph as it draws it — a slant set on the
	# face itself mangled glyphs drawn one at a time, and the browser's
	# synthetic italic is a skew of the drawn glyph anyway)
	_cache[key] = v
	return v
