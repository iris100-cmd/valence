extends "res://tests/lib/case.gd"
## The project settings that are decisions rather than defaults (PLAN.md).


func test_canvas_is_the_prototypes() -> void:
	eq(ProjectSettings.get_setting("display/window/size/viewport_width"), 960, "viewport width")
	eq(ProjectSettings.get_setting("display/window/size/viewport_height"), 540, "viewport height")


## every number in reference/golden.json was measured at 60 a second
func test_fixed_sixty_ticks() -> void:
	eq(Engine.physics_ticks_per_second, 60, "physics ticks per second")


## if the runner didn't really wait for a test that waits on frames, this one
## would make its check after the runner had already counted it: a FAIL
func test_runner_waits_for_frames() -> void:
	var before := Engine.get_physics_frames()
	await frames(5)
	check(Engine.get_physics_frames() - before >= 5, "five physics frames passed")
