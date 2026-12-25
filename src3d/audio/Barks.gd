## SD2Barks -- what ships say back when they are selected and ordered.
##
## Each hull class has two crews (voices); a line is rendered once per
## voice into assets/voice/sd2/<voice>_<event>_<n>.ogg.  pick() rotates
## lines and voices so the same clip never plays twice running.
class_name SD2Barks
extends RefCounted

## Radio crews by hull class.  fx "radio" for all.
const VOICES := {
	"f1": {"name": "Strike wing", "voice": "am_puck", "speed": 1.06, "fx": "radio", "klass": "fighter", "color": Color(0.6, 0.9, 1.0)},
	"f2": {"name": "Strike wing", "voice": "af_bella", "speed": 1.06, "fx": "radio", "klass": "fighter", "color": Color(0.6, 0.9, 1.0)},
	"c1": {"name": "Corvette", "voice": "am_liam", "speed": 1.02, "fx": "radio", "klass": "corvette", "color": Color(0.6, 0.9, 1.0)},
	"c2": {"name": "Corvette", "voice": "af_jessica", "speed": 1.02, "fx": "radio", "klass": "corvette", "color": Color(0.6, 0.9, 1.0)},
	"g1": {"name": "Frigate", "voice": "bm_george", "speed": 0.98, "fx": "radio", "klass": "frigate", "color": Color(0.6, 0.9, 1.0)},
	"g2": {"name": "Frigate", "voice": "af_sarah", "speed": 0.98, "fx": "radio", "klass": "frigate", "color": Color(0.6, 0.9, 1.0)},
	"k1": {"name": "Capital ship", "voice": "bm_fable", "speed": 0.95, "fx": "radio", "klass": "capital", "color": Color(0.6, 0.9, 1.0)},
	"k2": {"name": "Capital ship", "voice": "bf_lily", "speed": 0.95, "fx": "radio", "klass": "capital", "color": Color(0.6, 0.9, 1.0)},
	"u1": {"name": "Support crew", "voice": "am_eric", "speed": 1.0, "fx": "radio", "klass": "utility", "color": Color(0.6, 0.9, 1.0)},
	"u2": {"name": "Support crew", "voice": "af_river", "speed": 1.0, "fx": "radio", "klass": "utility", "color": Color(0.6, 0.9, 1.0)},
	"ms": {"name": "Sovereign", "voice": "af_heart", "speed": 0.96, "fx": "command", "klass": "mothership", "color": Color(0.55, 0.8, 1.0)},
}

## klass -> event -> lines.  Events: select, move, attack, guard, harvest, stop.
const LINES := {
	"fighter": {
		"select": ["Strike wing.", "Wing ready.", "Go ahead, Command.", "Lantern wing."],
		"move": ["Moving.", "On our way.", "Wing is moving.", "Copy, new heading."],
		"attack": ["Engaging.", "Weapons hot.", "Starting our run.", "We have them."],
		"guard": ["Escorting.", "On their wing.", "Covering."],
		"stop": ["Holding here."],
	},
	"corvette": {
		"select": ["Corvette here.", "Gunboat standing by.", "Command?"],
		"move": ["Corvette moving.", "Under way.", "New course, aye."],
		"attack": ["Guns on target.", "Corvette engaging.", "Closing to gun range."],
		"guard": ["Screening.", "Taking station."],
		"stop": ["All stop."],
	},
	"frigate": {
		"select": ["Frigate standing by.", "Bridge here.", "Awaiting orders."],
		"move": ["Helm is answering.", "Frigate under way.", "Coming about."],
		"attack": ["Batteries firing.", "Frigate engaging.", "Target is in range."],
		"guard": ["Holding the line.", "Taking up escort."],
		"stop": ["Frigate holding."],
	},
	"capital": {
		"select": ["Capital ship, standing by.", "Captain on the bridge.", "Your orders, Command."],
		"move": ["All ahead.", "Answering the helm.", "Making way."],
		"attack": ["All batteries, fire as she bears.", "Engaging the enemy.", "Main guns are ranging."],
		"guard": ["We have the watch.", "Standing guard."],
		"stop": ["All engines stop."],
	},
	"utility": {
		"select": ["Support crew.", "Ready to work.", "Go ahead."],
		"move": ["On the way.", "Moving out.", "Copy that."],
		"attack": ["We are not built for this.", "If you insist.", "Engaging. More or less."],
		"guard": ["Staying close.", "We will tag along."],
		"harvest": ["Harvesting.", "Back to the rock.", "Filling the hoppers."],
		"stop": ["Stopping."],
	},
	"mothership": {
		"select": ["Fleet Command.", "Sovereign standing by.", "Go ahead, Lantern."],
		"move": ["Sovereign is under way.", "All ahead, slow."],
		"attack": ["Sovereign's batteries are engaging."],
		"guard": ["Sovereign will hold here."],
		"stop": ["Sovereign holding station."],
	},
}

static var _rows: Array = []
static var _last := {}       # klass:event -> last id


## Every bark as [id, speaker, text], for the voice generator.
static func rows() -> Array:
	if not _rows.is_empty():
		return _rows
	for v in VOICES:
		var klass: String = VOICES[v]["klass"]
		var events: Dictionary = LINES[klass]
		for ev in events:
			var i := 1
			for text in events[ev]:
				_rows.append(["%s_%s_%d" % [v, ev, i], v, text])
				i += 1
	return _rows


static func klass_of(k: String) -> String:
	if LINES.has(k):
		return k
	return "utility" if k == "platform" else "fighter"


## A line id for a class and event, never the one played last, or "".
static func pick(klass: String, event: String) -> String:
	klass = klass_of(klass)
	var events: Dictionary = LINES[klass]
	if not events.has(event):
		return ""
	var crews: Array = []
	for v in VOICES:
		if VOICES[v]["klass"] == klass:
			crews.append(v)
	var options: Array = []
	for v in crews:
		for i in events[event].size():
			options.append("%s_%s_%d" % [v, event, i + 1])
	var key := klass + ":" + event
	var last: String = _last.get(key, "")
	if options.size() > 1:
		options.erase(last)
	var choice: String = options[randi() % options.size()]
	_last[key] = choice
	return choice
