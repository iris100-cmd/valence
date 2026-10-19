extends RefCounted
## The map editor over the world: the grid, your pieces outlined, the ghosts
## of what you rubbed out, and the rectangle you are dragging. A line-for-line
## port of the prototype's drawEditor, drawn where it drew it — in the world,
## between the warnings and the player.
##
## AMENDMENT — drawn where the world is. drawEditor ran inside the world's
## ctx.translate(0, -camY) and subtracted camY again, so everything it drew
## was off by the camera's height: 62px out on the cave floor, and at the
## sandbox (camY -1320) clean off the screen — the editor showed no grid, no
## cursor and none of your pieces anywhere but low down. (Measured: opening
## the editor at the sandbox changed no more pixels than a frame of ordinary
## animation does.) Faithful mode draws it the prototype's way.

const View := preload("res://render/view.gd")
const Editor := preload("res://core/sim/editor.gd")


static func draw_editor(v: View) -> void:
	var sim = v.sim
	if not sim.editing:
		return
	var c = v.c
	var cam := v.cam
	var W := v.W
	var H := v.H
	var grid: float = sim.grid
	# the prototype's own camY, which it took off twice; zero puts it right
	var camY: float = v.cam_y if sim.faithful else 0.0
	var top: float = v.cam_y              # the world's top edge, on screen
	c.save()
	# the grid, in world space
	c.stroke_style = "rgba(143,231,255,.10)"
	c.line_width = 1
	var gx0 := floorf(cam / grid) * grid
	var gy0 := floorf(v.cam_y / grid) * grid
	c.begin_path()
	var x := gx0
	while x < cam + W + grid:
		c.move_to(x - cam, 0 if sim.faithful else top)
		c.line_to(x - cam, H if sim.faithful else top + H)
		x += grid
	var y := gy0
	while y < v.cam_y + H + grid:
		c.move_to(0, y - camY)
		c.line_to(W, y - camY)
		y += grid
	c.stroke()
	# your pieces, outlined so you can tell them from the built-in map
	c.set_line_dash([5, 4])
	c.line_width = 1.6
	for m in sim.user_map:
		if m.t == "erase":
			continue
		c.stroke_style = "#8fe7ff"
		c.stroke_rect(m.x - cam, m.y - camY, m.w, m.h)
	# the ghosts of pieces you took out — click one again to bring it back
	c.stroke_style = "rgba(255,122,122,.85)"
	for m in sim.user_map:
		if m.t != "erase":
			continue
		var ex: float = m.x - cam
		var ey: float = m.y - camY
		c.stroke_rect(ex, ey, m.w, m.h)
		c.begin_path()
		c.move_to(ex, ey)
		c.line_to(ex + m.w, ey + m.h)
		c.move_to(ex + m.w, ey)
		c.line_to(ex, ey + m.h)
		c.stroke()
	c.set_line_dash([])
	# the rectangle you are dragging out right now
	var w := Editor.world(sim)
	var bru: Dictionary = Editor.BRUSHES[0]
	for b in Editor.BRUSHES:
		if b.k == sim.ed_brush:
			bru = b
	if sim.ed_drag != null:
		var r := Editor.drag_rect(sim)
		c.global_alpha = 0.55
		c.fill_style = bru.col
		c.fill_rect(r.position.x - cam, r.position.y - camY, r.size.x, r.size.y)
		c.global_alpha = 1
		c.stroke_style = "#eafdff"
		c.line_width = 2
		c.stroke_rect(r.position.x - cam, r.position.y - camY, r.size.x, r.size.y)
	else:
		# the cell under the cursor
		c.global_alpha = 0.4
		c.fill_style = bru.col
		c.fill_rect(Editor.snap(sim, w.x) - cam, Editor.snap(sim, w.y) - camY, grid, grid)
		c.global_alpha = 1
	c.restore()
