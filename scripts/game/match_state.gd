class_name MatchState
extends RefCounted
## 一局对战的纯数据状态：资源、人口、棋盘实体。


enum Faction { PLAYER = 0, ENEMY = 1 }
enum Phase { ECONOMY, DEPLOY, BATTLE, RESULT }

const COLS := 5
const ROWS := 8
const PLAYER_MAX_ROW := 3
const POPULATION_CAP := 8
const BASE_GOLD_INCOME := 20
const BASE_WOOD_INCOME := 10
const BATTLE_TICK_LIMIT := 48

var phase: Phase = Phase.ECONOMY
var round_index: int = 1
var gold: int = 80
var wood: int = 40
var population: int = 0
var battle_tick: int = 0
var result_text: String = ""
var next_entity_id: int = 1
var entities: Array[BoardEntity] = []
var occupancy: Dictionary = {} # Vector2i -> entity id


func reset_board() -> void:
	entities.clear()
	occupancy.clear()
	population = 0
	battle_tick = 0
	result_text = ""
	next_entity_id = 1


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < COLS and cell.y >= 0 and cell.y < ROWS


func is_player_half(cell: Vector2i) -> bool:
	return in_bounds(cell) and cell.y <= PLAYER_MAX_ROW


func get_entity(id: int) -> BoardEntity:
	for entity in entities:
		if entity.id == id:
			return entity
	return null


func entity_at(cell: Vector2i) -> BoardEntity:
	if not occupancy.has(cell):
		return null
	return get_entity(int(occupancy[cell]))


func living_entities() -> Array[BoardEntity]:
	var living: Array[BoardEntity] = []
	for entity in entities:
		if entity.alive:
			living.append(entity)
	return living


func living_of_faction(faction: int) -> Array[BoardEntity]:
	var living: Array[BoardEntity] = []
	for entity in entities:
		if entity.alive and entity.faction == faction:
			living.append(entity)
	return living


func spawn(def: EntityDef, faction: int, cell: Vector2i) -> BoardEntity:
	if not in_bounds(cell) or occupancy.has(cell):
		return null
	var entity := BoardEntity.new()
	entity.setup(next_entity_id, def, faction, cell)
	next_entity_id += 1
	entities.append(entity)
	occupancy[cell] = entity.id
	if faction == Faction.PLAYER and def.kind != EntityDef.Kind.TOWN_HALL:
		population += def.population_cost
	return entity


func remove_dead_from_occupancy() -> void:
	var stale: Array[Vector2i] = []
	for cell in occupancy.keys():
		var entity := get_entity(int(occupancy[cell]))
		if entity == null or not entity.alive:
			stale.append(cell)
	for cell in stale:
		occupancy.erase(cell)


func move_entity(entity: BoardEntity, to_cell: Vector2i) -> bool:
	if entity == null or not entity.alive:
		return false
	if not in_bounds(to_cell) or occupancy.has(to_cell):
		return false
	occupancy.erase(entity.cell)
	entity.cell = to_cell
	occupancy[to_cell] = entity.id
	return true


func count_kind(kind: EntityDef.Kind, faction: int, living_only: bool = true) -> int:
	var n := 0
	for entity in entities:
		if living_only and not entity.alive:
			continue
		if entity.faction == faction and entity.def.kind == kind:
			n += 1
	return n


func gold_mine_income() -> int:
	var income := 0
	for entity in living_of_faction(Faction.PLAYER):
		income += entity.def.gold_income
	return income


func apply_economy_income() -> void:
	gold += BASE_GOLD_INCOME + gold_mine_income()
	wood += BASE_WOOD_INCOME


func can_afford(def: EntityDef) -> bool:
	return gold >= def.gold_cost and wood >= def.wood_cost


func try_spend(def: EntityDef) -> bool:
	if not can_afford(def):
		return false
	if population + def.population_cost > POPULATION_CAP:
		return false
	gold -= def.gold_cost
	wood -= def.wood_cost
	return true


func refund_spend(def: EntityDef) -> void:
	gold += def.gold_cost
	wood += def.wood_cost
