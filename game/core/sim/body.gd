extends RefCounted
## Anything that moves through the solids: the player now, enemies in stage 2.
## Plain 64-bit floats, never Vector2 — Vector2 is 32-bit, and the reference
## numbers were measured with JavaScript's 64-bit arithmetic.

var x := 0.0
var y := 0.0
var w := 22.0
var h := 26.0
var vx := 0.0
var vy := 0.0
var grounded := false
## time left falling through a one-way after DOWN + jump
var drop_t := 0.0
