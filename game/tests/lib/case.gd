extends RefCounted
## What every test file extends. A test is any method whose name starts with
## test_. It reports through check / eq / near — never through assert(),
## which is stripped from release builds and stops the whole run in debug.
##
## A test that makes no checks at all is counted as a FAIL: from in here,
## that is what a test looks like when it hit a script error halfway.

var tree: SceneTree
var checks := 0
var failures: Array[String] = []


func check(ok: bool, what: String) -> bool:
	checks += 1
	if not ok:
		failures.append(what)
	return ok


func eq(got: Variant, want: Variant, what: String) -> bool:
	return check(got == want, "%s: got %s, want %s" % [what, got, want])


func near(got: float, want: float, tol: float, what: String) -> bool:
	return check(absf(got - want) <= tol, "%s: got %s, want %s ± %s" % [what, got, want, tol])


## let the game run: n physics ticks of exactly 1/60s each
func frames(n: int) -> void:
	for i in n:
		await tree.physics_frame
