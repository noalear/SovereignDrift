## A plain computer commander: builds a mixed fleet from its mothership and
## sends it at the nearest enemy mothership in waves.  The fleet module may
## replace it through Game.ai_factory.
class_name SD2BasicAI
extends Node

var team: SD2Team
var world: SD2World
var difficulty := 1
var _t := 3.0
var _wave_t := 60.0
var _wave := 0
const WANT := ["interceptor", "interceptor", "corvette", "bomber", "interceptor", "frigate",
	"corvette", "bomber", "frigate", "destroyer"]


func step(dt: float) -> void:
	if team.defeated:
		return
	_t -= dt
	_wave_t -= dt
	if _t > 0.0:
		return
	_t = 2.5 - 0.5 * difficulty
	var ms := world.mothership(team.id)
	if ms != null and ms.build_queue.size() < 2:
		var built: int = int(team.stats.get("built", 0)) + ms.build_queue.size()
		var id: String = WANT[built % WANT.size()]
		if ms.queue_build(id) != "" and team.can_afford(60.0):
			ms.queue_build("interceptor")
	if _wave_t <= 0.0:
		_wave += 1
		_wave_t = maxf(45.0, 110.0 - 15.0 * difficulty - _wave * 4.0)
		_attack()


func _army() -> Array:
	var out: Array = []
	for u in world.units_of(team.id):
		if not u.weapons.is_empty() and u.klass != "mothership":
			out.append(u)
	return out


func _attack() -> void:
	var army := _army()
	if army.size() < 4 + _wave:
		return
	var ms := world.mothership(team.id)
	var from: Vector3 = ms.pos if ms != null else army[0].pos
	var best: SD2Unit = null
	var bd := INF
	for e in world.enemies_of(team.id):
		if e.klass == "mothership" or e.is_builder():
			var d: float = from.distance_squared_to(e.pos)
			if d < bd:
				bd = d
				best = e
	if best == null and not world.enemies_of(team.id).is_empty():
		best = world.enemies_of(team.id)[0]
	if best == null:
		return
	# keep a third home on the first waves
	var send: Array = []
	for i in army.size():
		if _wave > 3 or i % 3 != 0:
			send.append(army[i])
	SD2Orders.attack_move(send, best.pos + (from - best.pos).normalized() * 200.0)
