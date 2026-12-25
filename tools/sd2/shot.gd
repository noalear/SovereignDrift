## Screenshot tool.  Needs a real renderer:
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . \
##       --rendering-driver vulkan -- --sd2-tool=shot --out=/tmp/sd2shots
## (lavapipe: apt-get install mesa-vulkan-drivers).  Options:
##   --scenario=sandbox|skirmish|<id>   --only=name   --out=dir
## Other threads: copy this file as tools/sd2/<area>_shot.gd for your own.
extends Node

var out_dir := "/tmp/sd2shots"
var scenario := "skirmish"
var only := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--scenario="): scenario = a.trim_prefix("--scenario=")
		elif a.begins_with("--only="): only = a.trim_prefix("--only=")
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_window().size = Vector2i(1920, 1080)
	await get_tree().process_frame
	await _run()
	get_tree().quit(0)


func snap(shot_name: String) -> void:
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [out_dir, shot_name])
	print("shot: %s/%s.png" % [out_dir, shot_name])


func sim(seconds: float) -> void:
	var w := Game.world
	var n := int(seconds * 30.0)
	for i in n:
		w.step(1.0 / 30.0)
	for i in 3:
		await get_tree().process_frame


func _want(n: String) -> bool:
	return only == "" or only == n


func _drift_shots() -> void:
	Game.test_mode = true
	var d: SD2Drift = Game.drift
	d.new_run({"seed": 5})
	d.open(self)
	await snap("10_drift_chart")
	d.screen._selected = int(d.choices()[0]["id"])
	d.screen._hover = int(d.choices()[0]["id"])
	d.screen._update_buttons()
	await snap("11_drift_choice")
	d.run["perks"] = {"hulls": 2, "gunnery": 1}
	d.offer_perks(3)
	await snap("12_drift_perks")
	d.take_perk(d.pending_perks[0])
	var n: Dictionary = d.choices()[0]
	n["kind"] = "ambush"
	d.travel(int(n["id"]))
	var w := Game.world
	w.auto_step = false
	Game.reveal_all = true
	await sim(34.0)
	var ms := w.mothership(Game.player_team_id)
	Game.camera.jump_to(ms.pos, 900.0)
	await snap("13_drift_ambush")
	d.abandon()


## --only=play: any scenario, a few moments apart, camera on your fleet.
func _play_shots() -> void:
	var secs := 20.0
	var dist := 700.0
	var fight := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--secs="): secs = float(a.trim_prefix("--secs="))
		elif a.begins_with("--dist="): dist = float(a.trim_prefix("--dist="))
		elif a == "--fight": fight = true
	var w := Game.start(scenario, {"seed": 7, "force_view": true})
	w.auto_step = false
	for i in 3:
		await sim(secs)
		var ms := w.mothership(Game.player_team_id)
		var at: Vector3 = ms.pos if ms != null else SD2Orders.centroid(w.units_of(Game.player_team_id))
		if fight:
			# where your ships are shooting
			var busy: Array = []
			for u in w.units_of(Game.player_team_id):
				if u.target != null and is_instance_valid(u.target) and u.target.alive and u.pos.distance_to(u.target.pos) < 400.0:
					busy.append(u)
			if not busy.is_empty():
				at = SD2Orders.centroid(busy)
		Game.camera.jump_to(at, dist)
		Game.camera.yaw = 0.7 + i * 0.9
		Game.camera.pitch = 0.3
		Game.camera.from_dict(Game.camera.to_dict())
		await snap("play_%s_%d" % [scenario, i])


func _run() -> void:
	if only == "drift":
		await _drift_shots()
		return
	if only == "play":
		await _play_shots()
		return
	var w := Game.start(scenario, {"seed": 7, "force_view": true})
	w.auto_step = false
	var cam := Game.camera
	var inp := Game.input
	var pid := Game.player_team_id
	var ms := w.mothership(pid)
	await sim(1.0)
	if _want("mothership"):
		cam.jump_to(ms.pos, 380.0)
		cam.yaw = 0.9; cam.pitch = 0.35
		cam.from_dict(cam.to_dict())
		await snap("01_mothership")
	if _want("fleet"):
		var mine: Array = []
		for u in w.units_of(pid):
			if u.klass != "mothership":
				mine.append(u)
		inp.select(mine)
		cam.focus_units(mine)
		cam.from_dict(cam.to_dict())
		await snap("02_fleet_selected")
		inp.begin_mode("move")
		inp.disc_point = inp.disc_center + Vector3(260, 0, -420)
		inp.disc_height = 120.0
		cam.dist = 900.0
		cam.from_dict(cam.to_dict())
		await snap("03_move_disc")
		inp.cancel_mode()
	if _want("battle"):
		# stage a fight in front of the camera
		var at := ms.pos + Vector3(0, 40, -700)
		var foe := 1
		for i in 8:
			w.spawn_unit("interceptor", foe, at + Vector3(i * 12 - 50, 0, -220), Vector3.BACK)
		w.spawn_unit("frigate", foe, at + Vector3(0, -10, -300), Vector3.BACK)
		w.spawn_unit("frigate", foe, at + Vector3(90, 20, -320), Vector3.BACK)
		var army: Array = []
		for u in w.units_of(pid):
			if not u.weapons.is_empty() and u.klass != "mothership":
				army.append(u)
		SD2Orders.attack_move(army, at + Vector3(0, 0, -200))
		Game.reveal_all = true
		await sim(16.0)
		inp.select(army)
		cam.focus_units(army)
		cam.dist = 420.0
		cam.yaw = 0.4; cam.pitch = 0.3
		cam.from_dict(cam.to_dict())
		await snap("04_battle")
		await sim(1.5)
		cam.dist = 160.0
		cam.from_dict(cam.to_dict())
		await snap("05_battle_close")
	if _want("sensors"):
		cam.set_sensors(true)
		cam.focus = Vector3(0, 0, -300)
		cam.from_dict(cam.to_dict())
		await snap("06_sensors")
		cam.set_sensors(false)
