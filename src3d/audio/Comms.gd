## SD2Comms -- who is talking.  A queue of voiced lines with subtitles.
##
## Story lines (say) play in order and are never dropped.  Status calls
## and unit barks (chatter) are polite: they only play when the channel is
## free, wait their turn briefly, and are dropped rather than pile up.
## Each line that starts is sent to the HUD through Bus.speech(speaker,
## text, clip) and the line_started / line_finished signals here.
##
## A clip is assets/voice/sd2/<id>.ogg; a line with no clip yet still
## shows its subtitle for a reading-speed length of time.  With no audio
## device the timing is the same (or zero when `instant` is set, which is
## how the tests run a whole mission in a moment).
class_name SD2Comms
extends Node

signal line_started(id: String, speaker: String, text: String, seconds: float)
signal line_finished(id: String)

const GAP := 0.35                 # between story lines
const CHATTER_GAP := 1.2          # quiet after a line before chatter may start
const CHATTER_COOLDOWN := 2.2     # between two chatter lines
const CHATTER_PATIENCE := 1.5     # a status call waits this long, then is dropped

static var instant := false
static var _shared: SD2Comms = null

var queue: Array = []             # story line ids waiting
var current := ""
var said := {}                    # id -> true once finished
var history: Array = []           # every id started, in order (tests, log screen)
var _left := 0.0
var _gap := 0.0
var _since := 99.0
var _chatter_wait := 0.0
var _pending_chatter := ""
var _chatter_skip := false
var emitting := false             # true while this node itself announces a line
var _pending_age := 0.0
var _player: AudioStreamPlayer = null
var _silent := false
var _is_chatter := false


## The one comms channel: the audio module's, or one made under `owner`.
static func shared(owner: Node) -> SD2Comms:
	if _shared != null and is_instance_valid(_shared):
		return _shared
	if owner == null:
		return null
	_shared = SD2Comms.new()
	_shared.name = "SD2Comms"
	owner.add_child(_shared)
	return _shared


func _enter_tree() -> void:
	if _shared == null or not is_instance_valid(_shared):
		_shared = self


func _exit_tree() -> void:
	if _shared == self:
		_shared = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_silent = DisplayServer.get_name() == "headless"
	if not _silent:
		_player = AudioStreamPlayer.new()
		_player.bus = "Voice" if AudioServer.get_bus_index("Voice") >= 0 else "Master"
		add_child(_player)


## Queue a story line.  now = cut in ahead of everything else.
func say(id: String, now := false) -> void:
	if id == "":
		return
	if now:
		queue.push_front(id)
		if _is_chatter and current != "":
			_finish()
	else:
		queue.append(id)
	if instant:
		_drain()


## A status call or bark: plays if the channel is free soon, else dropped.
func chatter(id: String) -> void:
	if id == "" or instant:
		return
	# the player's "Ship chatter" setting: off, less or normal
	var mod = Game.modules.get("audio")
	var level := str(mod.get("chatter_level")) if mod != null and mod.get("chatter_level") != null else "normal"
	if level == "off":
		return
	if level == "less":
		_chatter_skip = not _chatter_skip
		if _chatter_skip:
			return
	_pending_chatter = id
	_pending_age = 0.0


## The next rotating variant of a status call ("cmd_lost_frigate" ->
## cmd_lost_frigate_1, _2, ...), as chatter.
func status(stem: String) -> void:
	var options: Array = SD2Lines.variants(stem)
	if options.is_empty():
		return
	chatter(options[randi() % options.size()])


func busy() -> bool:
	return current != "" and not _is_chatter or not queue.is_empty()


func was_said(id: String) -> bool:
	return said.has(id)


## Drop everything (a mission ended or was abandoned).
func clear() -> void:
	queue.clear()
	_pending_chatter = ""
	if current != "":
		_finish()


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	_since += delta
	if _pending_chatter != "":
		_pending_age += delta
		if _pending_age > CHATTER_PATIENCE:
			_pending_chatter = ""
	if current != "":
		_left -= delta
		if _left <= 0.0:
			_finish()
		return
	if _gap > 0.0:
		_gap -= delta
		return
	if not queue.is_empty():
		_begin(queue.pop_front(), false)
		return
	if _pending_chatter != "":
		_chatter_wait -= delta
		if _since >= CHATTER_GAP and _chatter_wait <= 0.0:
			var id := _pending_chatter
			_pending_chatter = ""
			_chatter_wait = CHATTER_COOLDOWN
			_begin(id, true)
	else:
		_chatter_wait -= delta


func _drain() -> void:
	while not queue.is_empty():
		var id: String = queue.pop_front()
		history.append(id)
		said[id] = true
		line_started.emit(id, SD2Lines.speaker(id), SD2Lines.text(id), 0.0)
		line_finished.emit(id)


func _begin(id: String, is_chatter: bool) -> void:
	current = id
	_is_chatter = is_chatter
	history.append(id)
	var text := SD2Lines.text(id)
	var seconds := 0.6 + text.split(" ").size() / 2.7
	var clip := SD2Lines.clip_path(id)
	var has_clip := ResourceLoader.exists(clip)
	if has_clip and not _silent:
		var st: AudioStream = load(clip)
		if st != null:
			seconds = st.get_length()
			_player.stream = st
			_player.volume_db = -4.0 if is_chatter else 0.0
			_player.play()
	_left = seconds
	var who := SD2Lines.speaker(id)
	var info: Dictionary = SD2Lines.speaker_info(who)
	if not is_chatter:
		if SD2Audio.inst != null:
			SD2Audio.inst.duck(true)
		if info.get("fx", "") == "radio":
			SD2Audio.ui("comms_open", 0.6)
	line_started.emit(id, who, text, seconds)
	# barks are heard, not subtitled: they would flood the screen
	if not is_chatter or id.begins_with("cmd_"):
		emitting = true
		Bus.speech.emit(info.get("name", who), text, clip if has_clip else "")
		emitting = false


## A voiced line from outside the story (the interface's tutorial): it is
## heard like a story line and talks over any chatter.
func speak_clip(clip: String) -> void:
	if instant or _silent or _player == null or not ResourceLoader.exists(clip):
		return
	var st: AudioStream = load(clip)
	if st == null:
		return
	if current != "":
		_finish()
	_pending_chatter = ""
	current = "@" + clip.get_file().get_basename()
	_is_chatter = false
	_left = st.get_length()
	_player.stream = st
	_player.volume_db = 0.0
	_player.play()
	if SD2Audio.inst != null:
		SD2Audio.inst.duck(true)


func _finish() -> void:
	var id := current
	current = ""
	said[id] = true
	_since = 0.0
	if _player != null and _player.playing and _left > 0.05:
		_player.stop()
	if not _is_chatter:
		_gap = GAP
		if queue.is_empty() and SD2Audio.inst != null:
			SD2Audio.inst.duck(false)
	_is_chatter = false
	line_finished.emit(id)
