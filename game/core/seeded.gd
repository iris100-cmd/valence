extends RefCounted
## The prototype's deterministic noise for decoration, bit for bit:
##
##   function seeded(seed){ let s = seed >>> 0;
##     return () => { s = (s*1664525 + 1013904223) >>> 0; return s / 4294967296; }; }
##
## Every tuft, chip and stratum in the world is placed by one of these, seeded
## from the solid's x. Porting it exactly is what puts them in the same places.
## (s * 1664525 stays under 2^53, so JavaScript did this arithmetic exactly
## too; 64-bit ints and a 32-bit mask reproduce it.)

var _s: int


func _init(seed: int) -> void:
	_s = seed & 0xFFFFFFFF


func next() -> float:
	_s = (_s * 1664525 + 1013904223) & 0xFFFFFFFF
	return _s / 4294967296.0
