## Base for headless tests.  A test is tools/sd2/<name>_test.gd extending
## this; run it with
##   godot --headless --path . -- --sd2-test=<name>
## or all of them with tools/sd2/run_tests.sh.  Override run() (it may
## await); call check() for each assertion.  The process exits 0 when all
## checks pass, 1 otherwise.
class_name SD2Test
extends Node

var failures := 0
var checks := 0


func _ready() -> void:
	await get_tree().process_frame
	await run()
	print("%s: %d checks, %d failed" % [get_script().resource_path.get_file(), checks, failures])
	Game.stop()
	get_tree().quit(1 if failures > 0 else 0)


func run() -> void:
	pass


func check(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		print("  FAIL: ", what)
	else:
		print("  ok: ", what)


## A world with no view that only moves when you step it.
func start(scenario := "sandbox", options: Dictionary = {}) -> SD2World:
	var o := options.duplicate()
	o["view"] = false
	if not o.has("seed"):
		o["seed"] = 12345
	var w: SD2World = Game.start(scenario, o)
	w.auto_step = false
	return w


func advance(w: SD2World, seconds: float, dt := 1.0 / 30.0) -> void:
	var n := int(seconds / dt)
	for i in n:
		w.step(dt)
