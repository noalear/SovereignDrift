## Entry point.  Loads the modules, then either runs a headless test
## (-- --sd2-test=name) or a windowed tool (-- --sd2-tool=name), opens the UI module's title screen, or drops
## straight into a skirmish.
extends Node


func _ready() -> void:
	Game.set_host(self)
	DisplayServer.window_set_title("Sovereign Drift II")
	var test := ""
	var scenario := ""
	var tool_name := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sd2-test="):
			test = a.trim_prefix("--sd2-test=")
		elif a.begins_with("--sd2-tool="):
			tool_name = a.trim_prefix("--sd2-tool=")
		elif a.begins_with("--sd2-scenario="):
			scenario = a.trim_prefix("--sd2-scenario=")
	if test != "":
		Game.test_mode = true
		Game.load_modules()
		var path := "res://tools/sd2/%s_test.gd" % test
		if not ResourceLoader.exists(path):
			push_error("SD2: no test at %s" % path)
			get_tree().quit(2)
			return
		var script: GDScript = load(path) as GDScript
		if script == null or not script.can_instantiate():
			push_error("SD2: test %s does not load (parse error?)" % path)
			get_tree().quit(2)
			return
		var node: Node = script.new()
		node.name = "Test"
		add_child(node)
		return
	Game.load_modules()
	if tool_name != "":
		# a windowed helper (screenshots...): tools/sd2/<name>.gd, a Node
		var tp := "res://tools/sd2/%s.gd" % tool_name
		if not ResourceLoader.exists(tp):
			push_error("SD2: no tool at %s" % tp)
			get_tree().quit(2)
			return
		var tn: Node = load(tp).new()
		tn.name = "Tool"
		add_child(tn)
		return
	if scenario == "drift":
		Game.drift.open(self)
	elif scenario != "":
		Game.start(scenario)
	elif Game.menu_factory.is_valid():
		var menu: Node = Game.menu_factory.call()
		if menu != null:
			add_child(menu)
		else:
			Game.start("skirmish")
	else:
		Game.start("skirmish")
