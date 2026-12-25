## SD2Audio -- the 3D sound engine of Sovereign Drift II.
##
## Effects are pre-rendered Ogg files: the first game's set in assets/sfx
## and the fleet-scale set made by tools/sfx/generate_sd2.py in
## assets/sfx/sd2.  Most names have several variants that rotate.
##
## Hearing is built for a fleet camera.  A sound is placed in 3D (so it
## pans and moves with the view) but its loudness is worked out here, from
## how far the camera is from it measured against the sound's own size: a
## fighter's guns carry a few hundred units, a capital ship's death most
## of the map.  Far sounds arrive a moment late, duller, through the
## "WorldFar" bus.  Per-sound voice caps, retrigger gaps and priorities keep
## a two-hundred-ship battle from turning to mud.
##
## Everything is safe to call headless and before the node exists: the
## static calls do nothing without an instance, and the instance keeps a
## log instead of playing when there is no audio device.
##
##   SD2Audio.play_at("explode", pos)          one-shot in the world
##   SD2Audio.ui("ui_click")                   flat, on the UI bus
##   SD2Audio.loop_on(node3d, "eng_frigate")   a loop that follows a node
##   SD2Audio.mood("battle")                   the ambience bed
class_name SD2Audio
extends Node

const DIRS := ["res://assets/sfx/sd2/", "res://assets/sfx/"]
const POOL := 28
const UI_POOL := 6
const LOOP_POOL := 10
## A size-1 sound is at full level inside this many units of the camera.
const HEAR_REF := 320.0
const FAR_AT := 2.4           # in sizes: beyond this a sound goes to the far bus
const CUT_DB := -46.0
const SOUND_SPEED := 5200.0   # units per second, for the far delay (capped)

## name -> [max voices, min gap s, priority, pitch jitter, gain, size]
const SPEC := {
	"rapid": [5, 0.045, 3, 0.07, 0.62, 1.0],
	"w_autocannon": [5, 0.05, 3, 0.07, 0.62, 1.0],
	"w_pulse": [5, 0.05, 4, 0.06, 0.7, 1.3],
	"w_kinetic": [4, 0.07, 5, 0.05, 0.85, 2.0],
	"w_heavy": [4, 0.09, 6, 0.05, 1.0, 3.2],
	"w_flak": [4, 0.07, 4, 0.08, 0.75, 1.6],
	"w_ion": [3, 0.25, 6, 0.03, 0.9, 2.6],
	"w_ephyri": [4, 0.08, 5, 0.05, 0.8, 1.8],
	"w_skethra": [4, 0.07, 5, 0.07, 0.8, 1.6],
	"cannon": [4, 0.07, 5, 0.05, 0.85, 2.0],
	"battery": [4, 0.09, 6, 0.05, 1.0, 3.2],
	"missile": [4, 0.08, 5, 0.06, 0.8, 1.6],
	"torpedo": [4, 0.08, 5, 0.05, 0.85, 1.8],
	"beam": [4, 0.1, 4, 0.06, 0.7, 1.6],
	"hit": [4, 0.07, 3, 0.12, 0.6, 0.9],
	"hit_armor": [4, 0.07, 3, 0.1, 0.65, 1.0],
	"impact": [4, 0.06, 3, 0.1, 0.6, 0.9],
	"shield": [3, 0.09, 3, 0.1, 0.55, 1.0],
	"explode": [5, 0.05, 7, 0.1, 0.95, 2.0],
	"bigexplode": [3, 0.12, 8, 0.06, 1.0, 3.4],
	"capexplode": [2, 0.4, 9, 0.04, 1.0, 5.5],
	"megaexplode": [1, 1.0, 10, 0.0, 1.0, 9.0],
	"debris": [3, 0.2, 4, 0.1, 0.7, 2.0],
	"jump_charge": [2, 0.5, 9, 0.0, 1.0, 6.0],
	"jump_out": [2, 0.3, 9, 0.03, 1.0, 7.0],
	"jump_in": [3, 0.15, 8, 0.05, 0.95, 5.0],
	"snare": [1, 1.0, 9, 0.0, 1.0, 8.0],
	"flare_front": [1, 1.0, 9, 0.0, 1.0, 20.0],
	"lance_charge": [1, 1.0, 9, 0.0, 1.0, 8.0],
	"anchor_break": [1, 1.0, 10, 0.0, 1.0, 20.0],
	"anchor_wind": [1, 1.0, 9, 0.0, 1.0, 8.0],
	"ephyri_song": [1, 1.0, 9, 0.0, 0.9, 12.0],
	"ephyri_death": [1, 1.0, 10, 0.0, 1.0, 12.0],
	"flyby": [3, 0.3, 2, 0.12, 0.6, 0.8],
	"launch_bay": [3, 0.2, 4, 0.05, 0.7, 2.2],
	"ore_drop": [2, 0.3, 3, 0.06, 0.6, 1.6],
	"dock_clamp": [2, 0.3, 3, 0.05, 0.65, 1.6],
	"capture_done": [2, 0.5, 6, 0.0, 0.8, 3.0],
}
const DEFAULT_SPEC := [3, 0.08, 4, 0.05, 0.8, 1.5]

## Loops by hull class: [sample, gain, size, base pitch].  The first that
## exists is used; the old engine loops stand in until the SD2 set is in.
const ENGINES := {
	"fighter": [["eng_fighter", "engine1"], 0.34, 0.8, 1.0],
	"corvette": [["eng_corvette", "engine2"], 0.4, 1.1, 0.95],
	"frigate": [["eng_frigate", "engine3"], 0.5, 1.8, 0.9],
	"capital": [["eng_capital", "engine_large"], 0.6, 2.8, 0.85],
	"mothership": [["eng_mothership", "engine_large"], 0.7, 4.5, 0.7],
	"utility": [["eng_utility", "engine2"], 0.36, 1.0, 0.9],
}

## Ambience beds by mood: [sample, level].
const MOODS := {
	"calm": ["amb_space", 0.5],
	"tense": ["amb_tense", 0.55],
	"battle": ["amb_space", 0.4],
	"eerie": ["amb_eerie", 0.6],
}

static var inst: SD2Audio = null

var silent := false           # no audio device: keep a log, play nothing
var log: Array = []           # [[kind, name], ...] the last calls, for tests
var banks := {}               # name -> Array[AudioStream]
var _last_variant := {}
var _last_played := {}        # name -> msec
var _voices: Array = []       # [{p, name, prio, at, size, gain, pos}]
var _ui: Array[AudioStreamPlayer] = []
var _loops: Array = []        # [{p, key}]
var _emitters := {}           # instance id -> {node, name, gain, size, pitch}
var _delayed: Array = []      # [{t, name, pos, size_mul, gain_mul}]
var _amb: AudioStreamPlayer = null
var _amb_b: AudioStreamPlayer = null
var _battle: AudioStreamPlayer = null
var _mood := ""
var _intensity := 0.0
var _loop_t := 0.0
var _duck := 0.0              # 0..1, how hard speech is pressing the world down
var _sfx_bus := -1


# ----------------------------------------------------------------- static API

static func play_at(sound: String, pos: Vector3, size_mul := 1.0, gain_mul := 1.0) -> void:
	if inst != null:
		inst.play(sound, pos, size_mul, gain_mul)


static func ui(sound: String, gain := 1.0) -> void:
	if inst != null:
		inst.play_ui(sound, gain)


static func mood(mood_name: String) -> void:
	if inst != null:
		inst.set_mood(mood_name)


static func loop_on(node: Node3D, sound: String, gain := 0.5, size := 1.5, pitch := 1.0) -> void:
	if inst != null:
		inst.add_loop(node, sound, gain, size, pitch)


static func loop_off(node: Node3D) -> void:
	if inst != null and node != null:
		inst._emitters.erase(node.get_instance_id())


## A unit bark by event and hull class, through the comms queue.
static func bark(event: String, klass: String, _pos := Vector3.ZERO) -> void:
	if inst == null:
		return
	var comms := SD2Comms.shared(null)
	if comms != null:
		comms.chatter(SD2Barks.pick(klass, event))


## Battle heat near the camera, 0..1 (the ambience and chatter follow it).
static func intensity() -> float:
	return inst._intensity if inst != null else 0.0


# ------------------------------------------------------------------ life cycle

func _enter_tree() -> void:
	inst = self


func _exit_tree() -> void:
	if inst == self:
		inst = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	silent = DisplayServer.get_name() == "headless"
	_make_buses()
	if silent:
		return
	for i in POOL:
		var p := AudioStreamPlayer3D.new()
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		p.max_distance = 0.0
		p.panning_strength = 1.2
		p.attenuation_filter_cutoff_hz = 20500.0
		p.bus = "World"
		add_child(p)
		_voices.append({"p": p, "name": "", "prio": 0, "at": 0, "size": 1.0, "gain": 1.0, "pos": Vector3.ZERO})
	for i in UI_POOL:
		var u := AudioStreamPlayer.new()
		u.bus = "UI"
		add_child(u)
		_ui.append(u)
	for i in LOOP_POOL:
		var l := AudioStreamPlayer3D.new()
		l.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		l.max_distance = 0.0
		l.panning_strength = 1.0
		l.attenuation_filter_cutoff_hz = 20500.0
		l.bus = "World"
		add_child(l)
		_loops.append({"p": l, "key": 0})
	_amb = _bed()
	_amb_b = _bed()
	_battle = _bed()


func _bed() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = "Ambience"
	p.volume_db = -60.0
	add_child(p)
	return p


func _make_buses() -> void:
	# "SFX", "UI", "Voice" and "Ambience" are the player's volume sliders;
	# "World" (and "WorldFar" into it) sits under SFX so speech can press
	# the battle down without touching the slider
	_bus("SFX", "Master")
	_bus("World", "SFX")
	_bus("WorldFar", "World")
	_bus("UI", "Master")
	_bus("Voice", "Master")
	_bus("Ambience", "Master")
	_sfx_bus = AudioServer.get_bus_index("World")
	var far := AudioServer.get_bus_index("WorldFar")
	if AudioServer.get_bus_effect_count(far) == 0:
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 1500.0
		lp.resonance = 0.4
		AudioServer.add_bus_effect(far, lp)
		var rv := AudioEffectReverb.new()
		rv.room_size = 0.85
		rv.damping = 0.6
		rv.wet = 0.22
		rv.dry = 0.85
		AudioServer.add_bus_effect(far, rv)
	if AudioServer.get_bus_effect_count(_sfx_bus) == 0:
		var comp := AudioEffectCompressor.new()
		comp.threshold = -14.0
		comp.ratio = 3.0
		comp.attack_us = 8000.0
		comp.release_ms = 180.0
		AudioServer.add_bus_effect(_sfx_bus, comp)
	var master := AudioServer.get_bus_index("Master")
	var has_limiter := false
	for i in AudioServer.get_bus_effect_count(master):
		if AudioServer.get_bus_effect(master, i) is AudioEffectHardLimiter:
			has_limiter = true
	if not has_limiter:
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -0.6
		AudioServer.add_bus_effect(master, lim)


func _bus(bus_name: String, send: String) -> void:
	if AudioServer.get_bus_index(bus_name) >= 0:
		return
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, bus_name)
	AudioServer.set_bus_send(i, send)


## Volume of a bus as a 0..1 slider value (the settings screen calls this).
static func set_bus_volume(bus_name: String, value: float) -> void:
	var i := AudioServer.get_bus_index(bus_name)
	if i >= 0:
		AudioServer.set_bus_volume_db(i, linear_to_db(clampf(value, 0.0001, 1.0)))
		AudioServer.set_bus_mute(i, value <= 0.001)


# ------------------------------------------------------------------- samples

## Every variant of a sound, loaded once.  Empty when it does not exist.
func bank(sound: String) -> Array:
	if banks.has(sound):
		return banks[sound]
	var out: Array = []
	for dir in DIRS:
		for i in range(1, 10):
			var path := "%s%s_%02d.ogg" % [dir, sound, i]
			if not ResourceLoader.exists(path):
				break
			out.append(load(path))
		if not out.is_empty():
			break
	banks[sound] = out
	return out


## Sounds and command voice lines are read from disk a few each frame from
## start-up on, so the first shot, explosion or status call of a battle
## never stalls a frame.  warm_all() finishes the job at once.
var _warm_todo: Array = []      # ["bank", name] or ["clip", path]
var _warm_listed := false
var _kept := {}                 # path -> stream, held so it stays loaded


func _warm_list() -> void:
	_warm_listed = true
	var seen := {}
	var dir := DirAccess.open(DIRS[0])
	if dir != null:
		for f in dir.get_files():
			var file := f.trim_suffix(".import")
			if not file.ends_with(".ogg") or file.length() < 8:
				continue
			var sound := file.substr(0, file.length() - 7)      # drop "_NN.ogg"
			if not seen.has(sound):
				seen[sound] = true
				_warm_todo.append(["bank", sound])
	for id in SD2Lines.all():
		if str(id).begins_with("cmd_"):
			_warm_todo.append(["clip", SD2Lines.clip_path(id)])


func _warm_some(n: int) -> void:
	if not _warm_listed:
		_warm_list()
	while n > 0 and not _warm_todo.is_empty():
		var job: Array = _warm_todo.pop_back()
		if job[0] == "bank":
			bank(job[1])
		elif not _kept.has(job[1]) and ResourceLoader.exists(job[1]):
			_kept[job[1]] = load(job[1])
		n -= 1


func warm_all() -> void:
	if not silent:
		_warm_some(100000)


func warm_left() -> int:
	return _warm_todo.size() if _warm_listed else -1


func has_sound(sound: String) -> bool:
	return not bank(sound).is_empty()


## A sound that plays round and round (engines, beds).  The files are cut
## to loop cleanly; the flag is set here so the import settings do not
## have to carry it.
func _looped(sound: String) -> AudioStream:
	var st := _stream(sound)
	if st is AudioStreamOggVorbis and not st.loop:
		st.loop = true
	return st


func _stream(sound: String) -> AudioStream:
	var b := bank(sound)
	if b.is_empty():
		return null
	var i := randi() % b.size()
	if b.size() > 1 and i == int(_last_variant.get(sound, -1)):
		i = (i + 1) % b.size()
	_last_variant[sound] = i
	return b[i]


## The first of several names that has samples (new set first, old as a stand-in).
func first_of(names: Array) -> String:
	for n in names:
		if has_sound(n):
			return n
	return ""


# -------------------------------------------------------------------- hearing

func _camera() -> Camera3D:
	var vp := get_viewport()
	return vp.get_camera_3d() if vp != null else null


## How loud (dB, relative) and how far (in sizes) a sound of that size is
## from where the player is looking.
func hear(pos: Vector3, size: float) -> Vector2:
	var cam := _camera()
	if cam == null:
		return Vector2(0.0, 0.0)
	var d := cam.global_position.distance_to(pos)
	var rel := d / (HEAR_REF * maxf(size, 0.1))
	var db := -20.0 * log(1.0 + pow(rel, 1.35)) / log(10.0)
	return Vector2(db, rel)


# -------------------------------------------------------------------- one-shots

func play(sound: String, pos: Vector3, size_mul := 1.0, gain_mul := 1.0) -> void:
	_note("play", sound)
	if silent:
		return
	var spec: Array = SPEC.get(sound, DEFAULT_SPEC)
	var now := Time.get_ticks_msec()
	if now - int(_last_played.get(sound, -100000)) < int(float(spec[1]) * 1000.0):
		return
	var size: float = float(spec[5]) * size_mul
	var h := hear(pos, size)
	var db := h.x + linear_to_db(float(spec[4]) * gain_mul)
	if db < CUT_DB:
		return
	var st := _stream(sound)
	if st == null:
		return
	_last_played[sound] = now
	# far sounds arrive late
	var cam := _camera()
	var delay := 0.0
	if cam != null and h.y > 1.0:
		delay = minf(cam.global_position.distance_to(pos) / SOUND_SPEED, 0.7)
	if delay > 0.06:
		_delayed.append({"t": delay, "st": st, "name": sound, "pos": pos, "db": db, "far": h.y > FAR_AT, "spec": spec})
	else:
		_start(st, sound, pos, db, h.y > FAR_AT, spec)
	if int(spec[2]) >= 7:
		_intensity = minf(_intensity + 0.12 * size, 1.0)
	else:
		_intensity = minf(_intensity + 0.012, 1.0)


func _start(st: AudioStream, sound: String, pos: Vector3, db: float, far: bool, spec: Array) -> void:
	var v := _voice(sound, int(spec[0]), int(spec[2]))
	if v.is_empty():
		return
	var p: AudioStreamPlayer3D = v.p
	p.stream = st
	p.global_position = pos
	p.volume_db = db
	p.pitch_scale = 1.0 + randf_range(-1.0, 1.0) * float(spec[3])
	p.bus = "WorldFar" if far else "World"
	p.play()
	v.name = sound
	v.prio = int(spec[2])
	v.at = Time.get_ticks_msec()


## A free voice, or one to steal: never more than `cap` of one sound, and
## never from a sound of higher priority.
func _voice(sound: String, cap: int, prio: int) -> Dictionary:
	var same: Array = []
	var free: Dictionary = {}
	var weakest: Dictionary = {}
	for v in _voices:
		var playing: bool = v.p.playing
		if not playing:
			if free.is_empty():
				free = v
			continue
		if v.name == sound:
			same.append(v)
		if weakest.is_empty() or v.prio < weakest.prio or (v.prio == weakest.prio and v.at < weakest.at):
			weakest = v
	if same.size() >= cap:
		var oldest: Dictionary = same[0]
		for v in same:
			if v.at < oldest.at:
				oldest = v
		return oldest
	if not free.is_empty():
		return free
	if not weakest.is_empty() and weakest.prio <= prio:
		return weakest
	return {}


func play_ui(sound: String, gain := 1.0) -> void:
	_note("ui", sound)
	if silent:
		return
	var st := _stream(sound)
	if st == null:
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_played.get("ui:" + sound, -100000)) < 40:
		return
	_last_played["ui:" + sound] = now
	for p in _ui:
		if not p.playing:
			p.stream = st
			p.volume_db = linear_to_db(gain)
			p.play()
			return
	_ui[0].stream = st
	_ui[0].volume_db = linear_to_db(gain)
	_ui[0].play()


func _note(kind: String, sound: String) -> void:
	log.append([kind, sound])
	if log.size() > 400:
		log = log.slice(200)


# ------------------------------------------------------------------------ loops

## A looping sound that follows a node (an engine, a mining beam).  Only
## the loudest LOOP_POOL emitters get a real voice at any moment.
func add_loop(node: Node3D, sound: String, gain := 0.5, size := 1.5, pitch := 1.0) -> void:
	if node == null:
		return
	_emitters[node.get_instance_id()] = {"node": node, "name": sound, "gain": gain, "size": size, "pitch": pitch}


## The engine loop for a unit, by its hull class.
func add_engine(unit: Node3D, klass: String) -> void:
	if not ENGINES.has(klass):
		return
	var e: Array = ENGINES[klass]
	var sound := first_of(e[0]) if not silent else str(e[0][0])
	if sound != "":
		add_loop(unit, sound, e[1], e[2], e[3])


func _update_loops() -> void:
	var ranked: Array = []
	for key in _emitters.keys():
		var e: Dictionary = _emitters[key]
		if not is_instance_valid(e.node) or not e.node.is_inside_tree():
			_emitters.erase(key)
			continue
		if not e.node.visible:
			continue
		var drive := 1.0
		var pitch: float = e.pitch
		if "speed" in e.node and "max_speed" in e.node:
			var f: float = clampf(float(e.node.speed) / maxf(float(e.node.max_speed), 1.0), 0.0, 1.0)
			drive = 0.35 + 0.65 * f
			pitch *= 0.9 + 0.2 * f
		var h := hear(e.node.global_position, e.size)
		var db: float = h.x + linear_to_db(float(e.gain) * drive)
		if db > CUT_DB + 8.0:
			ranked.append([db, key, pitch, h.y > FAR_AT])
	ranked.sort_custom(func(a, b): return a[0] > b[0])
	var want := {}
	for i in mini(ranked.size(), LOOP_POOL):
		want[ranked[i][1]] = ranked[i]
	# release voices whose emitter fell out of the top set
	for l in _loops:
		if l.key != 0 and not want.has(l.key):
			l.p.stop()
			l.key = 0
	for key in want:
		var row: Array = want[key]
		var slot: Dictionary = {}
		for l in _loops:
			if l.key == key:
				slot = l
				break
		if slot.is_empty():
			for l in _loops:
				if l.key == 0:
					slot = l
					break
			if slot.is_empty():
				continue
			var st := _looped(_emitters[key].name)
			if st == null:
				continue
			slot.key = key
			slot.p.stream = st
			slot.p.volume_db = row[0] - 12.0
			slot.p.play(randf() * 2.0)
		var p: AudioStreamPlayer3D = slot.p
		p.global_position = _emitters[key].node.global_position
		p.volume_db = lerpf(p.volume_db, row[0], 0.35)
		p.pitch_scale = lerpf(p.pitch_scale, row[2], 0.25)
		p.bus = "WorldFar" if row[3] else "World"


# --------------------------------------------------------------------- ambience

func set_mood(mood_name: String) -> void:
	_note("mood", mood_name)
	if mood_name == _mood or not MOODS.has(mood_name):
		return
	_mood = mood_name
	if silent:
		return
	var st := _looped(MOODS[mood_name][0])
	if st == null:
		st = _looped("amb_space")
	# swap the two bed players so the old mood fades under the new one
	var t := _amb
	_amb = _amb_b
	_amb_b = t
	if st != null and _amb.stream != st:
		_amb.stream = st
		_amb.play(randf() * 4.0)
	elif st != null and not _amb.playing:
		_amb.play()


func stop_ambience() -> void:
	_mood = ""
	_intensity = 0.0


func _update_ambience(delta: float) -> void:
	var level := 0.0
	if _mood != "":
		level = float(MOODS[_mood][1])
	_fade(_amb, level, delta, 0.6)
	_fade(_amb_b, 0.0, delta, 0.6)
	# the distant-battle bed follows the heat of the fight
	if _battle.stream == null:
		_battle.stream = _looped("amb_battle")
	var heat := clampf((_intensity - 0.15) * 1.4, 0.0, 1.0)
	if _mood == "":
		heat = 0.0
	if heat > 0.01 and _battle.stream != null and not _battle.playing:
		_battle.play(randf() * 4.0)
	_fade(_battle, heat * 0.7, delta, 0.9)
	_intensity = maxf(_intensity - delta * 0.07, 0.0)


func _fade(p: AudioStreamPlayer, target: float, delta: float, rate: float) -> void:
	var cur := db_to_linear(p.volume_db)
	cur = move_toward(cur, target, delta * rate)
	p.volume_db = linear_to_db(maxf(cur, 0.0001))
	if cur <= 0.0005 and target <= 0.0 and p.playing:
		p.stop()


# ------------------------------------------------------------------------- tick

## Speech presses the world down a little while someone is talking.
func duck(on: bool) -> void:
	_duck = 1.0 if on else 0.0


func _process(delta: float) -> void:
	if silent:
		return
	_warm_some(3)
	var i := 0
	while i < _delayed.size():
		var d: Dictionary = _delayed[i]
		d.t -= delta
		if d.t <= 0.0:
			_start(d.st, d.name, d.pos, d.db, d.far, d.spec)
			_delayed.remove_at(i)
		else:
			i += 1
	_loop_t -= delta
	if _loop_t <= 0.0:
		_loop_t = 0.12
		_update_loops()
	_update_ambience(delta)
	if _sfx_bus >= 0:
		var want := -5.0 * _duck
		var cur := AudioServer.get_bus_volume_db(_sfx_bus)
		AudioServer.set_bus_volume_db(_sfx_bus, move_toward(cur, want, delta * 14.0))
