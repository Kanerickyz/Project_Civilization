class_name RunState
extends RefCounted
## 一局远征进度：三资源、时代、节点完成与终局结果。


enum Age { DARK = 1, FEUDAL = 2 }
enum Outcome { ONGOING = 0, WON = 1, LOST = 2 }

const CIVILIZATION_NAME := "法兰克"
## 皇室战争式个位开局：够开几栋建筑 / 招少量兵，逼选择而非无脑刷。
const START_FOOD := 10
const START_GOLD := 8
const START_WOOD := 12
## 升时代只耗黄金。
const AGE_UP_GOLD := 6
const AGE_UP_WOOD := 0


var seed_value: int = 0
var food: int = START_FOOD
var gold: int = START_GOLD
var wood: int = START_WOOD
var age: int = Age.DARK
var graph: RunGraph
var standing_at: int = 0
var completed: Dictionary = {} # int id -> true
var outcome: int = Outcome.ONGOING
var status_text: String = ""
## 跨战斗节点携带的己方建筑（含残血/解锁/派工）；机动单位与花名册兵力不携带，下一节点空编。败局清空。
var army_snapshot: Array = []


func setup(p_seed: int) -> void:
	seed_value = p_seed
	food = START_FOOD
	gold = START_GOLD
	wood = START_WOOD
	age = Age.DARK
	graph = RunGraph.generate(p_seed)
	standing_at = graph.start_id
	completed.clear()
	completed[graph.start_id] = true
	outcome = Outcome.ONGOING
	status_text = ""
	army_snapshot.clear()


func set_army_snapshot(entries: Array) -> void:
	army_snapshot = entries.duplicate(true)


func clear_army_snapshot() -> void:
	army_snapshot.clear()


func has_army_snapshot() -> bool:
	return not army_snapshot.is_empty()


func age_label() -> String:
	return "封建时代" if age >= Age.FEUDAL else "黑暗时代"


func can_build_kind(kind: EntityDef.Kind) -> bool:
	## 与 MatchState 一致：兵种由军事建筑绑定小队产出，不可单独造。
	match kind:
		EntityDef.Kind.HOUSE, EntityDef.Kind.FARM, EntityDef.Kind.MILL, \
		EntityDef.Kind.LUMBER_CAMP, EntityDef.Kind.GOLD_MINE, EntityDef.Kind.BARRACKS, \
		EntityDef.Kind.PALISADE_WALL, EntityDef.Kind.PALISADE_GATE, EntityDef.Kind.DOCK, \
		EntityDef.Kind.LANDMARK_CHAMBER:
			return true
		EntityDef.Kind.ARROW_TOWER, EntityDef.Kind.ARCHERY_RANGE, EntityDef.Kind.STABLE, \
		EntityDef.Kind.SIEGE_WORKSHOP, EntityDef.Kind.BLACKSMITH, EntityDef.Kind.MARKET, \
		EntityDef.Kind.MONASTERY, EntityDef.Kind.UNIVERSITY, EntityDef.Kind.KEEP, \
		EntityDef.Kind.STONE_WALL, EntityDef.Kind.STONE_GATE, \
		EntityDef.Kind.LANDMARK_CAVALRY_SCHOOL:
			return age >= Age.FEUDAL
		_:
			return false


func can_age_up() -> bool:
	return age < Age.FEUDAL and gold >= AGE_UP_GOLD


func try_age_up() -> bool:
	if not can_age_up():
		return false
	gold -= AGE_UP_GOLD
	age = Age.FEUDAL
	return true


func apply_node_rewards(reward_food: int, reward_gold: int, reward_wood: int) -> void:
	food += maxi(reward_food, 0)
	gold += maxi(reward_gold, 0)
	wood += maxi(reward_wood, 0)


func is_completed(id: int) -> bool:
	return bool(completed.get(id, false))


func is_reachable(id: int) -> bool:
	if outcome != Outcome.ONGOING:
		return false
	if is_completed(id):
		return false
	for done_id in completed.keys():
		var node := graph.get_node(int(done_id))
		if node == null:
			continue
		if id in node.edges:
			return true
	return false


func reachable_ids() -> Array[int]:
	var result: Array[int] = []
	for node in graph.nodes:
		if is_reachable(node.id):
			result.append(node.id)
	return result


func mark_completed(id: int) -> void:
	completed[id] = true
	standing_at = id
	var node := graph.get_node(id)
	if node != null and node.type == RunGraph.NodeType.FINAL:
		outcome = Outcome.WON
		status_text = "远征胜利：要塞已攻破"


func fail_run(reason: String) -> void:
	outcome = Outcome.LOST
	status_text = reason if not reason.is_empty() else "远征失败"


func sync_resources_from_match(match_food: int, match_gold: int, match_wood: int, match_age: int) -> void:
	food = match_food
	gold = match_gold
	wood = match_wood
	age = match_age
