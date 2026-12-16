class_name MatchState
extends RefCounted
## 一局对战的纯数据状态：资源、人口、棋盘实体。


enum Faction { PLAYER = 0, ENEMY = 1 }
enum Phase { ECONOMY, DEPLOY, BATTLE, RESULT }
enum BattleGoal { OUTPOSTS = 0, CLEAR_WAVES = 1 }
enum Age { DARK = 1, FEUDAL = 2 }

const COLS := 5
const ROWS := 8
const PLAYER_MAX_ROW := 3
const POPULATION_CAP := 16
## 皇室战争式个位经济：基础经营收入与建筑产量同量级。
const BASE_FOOD_INCOME := 3
const BASE_GOLD_INCOME := 2
const BASE_WOOD_INCOME := 2
## 即时战最长秒数（逐步刷敌 + 经营产兵并行，需留清场窗口）。
const BATTLE_TIME_LIMIT := 90.0
const UNIT_RADIUS := 0.22
## 升时代只耗黄金。
const AGE_UP_GOLD := 6
const AGE_UP_WOOD := 0


var phase: Phase = Phase.ECONOMY
var round_index: int = 1
var food: int = 10
var gold: int = 8
var wood: int = 12
var population: int = 0
## 闲置村民（未派工）；在岗数记在各资源建筑 assigned_villagers。
var idle_villagers: int = 1
var age: int = Age.DARK
var battle_goal: BattleGoal = BattleGoal.OUTPOSTS
var outpost_count: int = 2
## 节点深度难度（0=起点邻接，越大敌军越多）。
var difficulty: int = 0
var battle_time: float = 0.0
var battle_tick: int = 0 ## 兼容旧 HUD：约等于 floor(battle_time / 0.35)
var result_text: String = ""
var next_entity_id: int = 1
var entities: Array[BoardEntity] = []
var occupancy: Dictionary = {} # Vector2i -> entity id（仅建筑占格；机动单位不占格）
var spawned_wave_mask: int = 0
## 即时制敌军待刷队列（Kind）；空且 ARMY_SPAWNED_BIT 表示编制刷完。
var enemy_spawn_queue: Array = []
var enemy_spawn_accum: float = 0.0
var enemy_spawn_total: int = 0
var from_run: bool = false
var run_node_title: String = ""
var run_is_final: bool = false
## 最近一次经营收入（基础 + 建筑）；供 HUD 展示。
var last_income_food: int = 0
var last_income_gold: int = 0
var last_income_wood: int = 0
var last_income_note: String = ""


static func cell_center(cell: Vector2i) -> Vector2:
	return Vector2(float(cell.x) + 0.5, float(cell.y) + 0.5)


static func pos_to_cell(pos: Vector2) -> Vector2i:
	return Vector2i(int(floor(pos.x)), int(floor(pos.y)))


## 格子只服务建筑落点；机动单位连续坐标自由站位，不占格。
static func claims_cell(def: EntityDef) -> bool:
	return def != null and def.is_building


func reset_board() -> void:
	entities.clear()
	occupancy.clear()
	population = 0
	battle_time = 0.0
	battle_tick = 0
	result_text = ""
	next_entity_id = 1
	spawned_wave_mask = 0
	enemy_spawn_queue.clear()
	enemy_spawn_accum = 0.0
	enemy_spawn_total = 0


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < COLS and cell.y >= 0 and cell.y < ROWS


func is_player_half(cell: Vector2i) -> bool:
	return in_bounds(cell) and cell.y <= PLAYER_MAX_ROW


func clamp_world_pos(pos: Vector2) -> Vector2:
	return Vector2(
		clampf(pos.x, UNIT_RADIUS, float(COLS) - UNIT_RADIUS),
		clampf(pos.y, UNIT_RADIUS, float(ROWS) - UNIT_RADIUS)
	)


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
	if not in_bounds(cell):
		return null
	if claims_cell(def) and occupancy.has(cell):
		return null
	var entity := BoardEntity.new()
	entity.setup(next_entity_id, def, faction, cell)
	next_entity_id += 1
	entities.append(entity)
	if claims_cell(def):
		occupancy[cell] = entity.id
	if faction == Faction.PLAYER and def.kind != EntityDef.Kind.TOWN_HALL:
		population += def.population_cost
	return entity


func spawn_at_pos(def: EntityDef, faction: int, world_pos: Vector2) -> BoardEntity:
	var entity := BoardEntity.new()
	entity.setup(next_entity_id, def, faction, pos_to_cell(clamp_world_pos(world_pos)))
	entity.pos = clamp_world_pos(world_pos)
	entity.sync_cell_from_pos()
	next_entity_id += 1
	entities.append(entity)
	# 仅建筑占格；机动单位自由站位。
	if claims_cell(def) and in_bounds(entity.cell) and not occupancy.has(entity.cell):
		occupancy[entity.cell] = entity.id
	if faction == Faction.PLAYER and def.kind != EntityDef.Kind.TOWN_HALL:
		population += def.population_cost
	return entity


func remove_dead_from_occupancy() -> void:
	var stale: Array[Vector2i] = []
	for cell in occupancy.keys():
		var entity := get_entity(int(occupancy[cell]))
		if entity == null or not entity.alive or not claims_cell(entity.def):
			stale.append(cell)
	for cell in stale:
		occupancy.erase(cell)


func move_entity(entity: BoardEntity, to_cell: Vector2i) -> bool:
	## 仅建筑格间迁移（机动单位请用 move_entity_world）。
	if entity == null or not entity.alive or not claims_cell(entity.def):
		return false
	if not in_bounds(to_cell) or occupancy.has(to_cell):
		return false
	occupancy.erase(entity.cell)
	entity.cell = to_cell
	entity.pos = cell_center(to_cell)
	occupancy[to_cell] = entity.id
	return true


## 连续移动：更新世界坐标；机动单位永不占格。
func move_entity_world(entity: BoardEntity, to_pos: Vector2) -> void:
	if entity == null or not entity.alive:
		return
	if not claims_cell(entity.def):
		if occupancy.has(entity.cell) and int(occupancy[entity.cell]) == entity.id:
			occupancy.erase(entity.cell)
	entity.pos = clamp_world_pos(to_pos)
	entity.sync_cell_from_pos()


func snap_mobile_units_to_grid() -> void:
	## 战后：建筑对齐格心并占格；机动单位保持连续坐标，不抢格。
	for entity in living_entities():
		if claims_cell(entity.def):
			entity.pos = cell_center(entity.cell)
			if not occupancy.has(entity.cell):
				occupancy[entity.cell] = entity.id
			continue
		if occupancy.has(entity.cell) and int(occupancy[entity.cell]) == entity.id:
			occupancy.erase(entity.cell)
		entity.pos = clamp_world_pos(entity.pos)
		entity.sync_cell_from_pos()


func count_kind(kind: EntityDef.Kind, faction: int, living_only: bool = true) -> int:
	var n := 0
	for entity in entities:
		if living_only and not entity.alive:
			continue
		if entity.faction == faction and entity.def.kind == kind:
			n += 1
	return n


func _building_yield_multiplier(entity: BoardEntity) -> int:
	if entity == null or entity.def == null:
		return 0
	## 经济资源点自动收获：至少按 1× 基础产量；在岗村民可继续倍增。
	if ContentCatalog.is_resource_workplace(entity.def.kind):
		return maxi(entity.assigned_villagers, 1)
	return 1


func food_building_income() -> int:
	var income := 0
	for entity in living_of_faction(Faction.PLAYER):
		if not entity.def.is_building:
			continue
		income += entity.def.food_income * _building_yield_multiplier(entity)
	return income


func gold_building_income() -> int:
	var income := 0
	for entity in living_of_faction(Faction.PLAYER):
		if not entity.def.is_building:
			continue
		income += entity.def.gold_income * _building_yield_multiplier(entity)
	return income


func wood_building_income() -> int:
	var income := 0
	for entity in living_of_faction(Faction.PLAYER):
		if not entity.def.is_building:
			continue
		income += entity.def.wood_income * _building_yield_multiplier(entity)
	return income


func assigned_villager_total() -> int:
	var n := 0
	for entity in living_of_faction(Faction.PLAYER):
		if entity.def != null and entity.def.is_building:
			n += maxi(entity.assigned_villagers, 0)
	return n


func villager_total() -> int:
	return maxi(idle_villagers, 0) + assigned_villager_total()


## 每回合城镇中心生产 1 名闲置村民（占人口）。
func try_produce_villager() -> bool:
	if population + 1 > population_cap():
		return false
	idle_villagers += 1
	population += 1
	return true


func try_assign_villager_to(building: BoardEntity) -> bool:
	if building == null or not building.alive or building.def == null:
		return false
	if not ContentCatalog.is_resource_workplace(building.def.kind):
		return false
	if idle_villagers <= 0:
		return false
	idle_villagers -= 1
	building.assigned_villagers += 1
	return true


func try_unassign_villager_from(building: BoardEntity) -> bool:
	if building == null or building.def == null:
		return false
	if building.assigned_villagers <= 0:
		return false
	building.assigned_villagers -= 1
	idle_villagers += 1
	return true


## 兼容旧调用名。
func gold_mine_income() -> int:
	return gold_building_income()


func population_cap() -> int:
	var cap := POPULATION_CAP
	for entity in living_of_faction(Faction.PLAYER):
		cap += entity.def.population_bonus
	return cap


## 经营/部署节拍：仅按存活经济建筑产量入账（不含回合基础收入）。
## 返回是否有产出；供 MatchController 自动收获调用。
func apply_economy_building_tick() -> bool:
	var from_food := food_building_income()
	var from_gold := gold_building_income()
	var from_wood := wood_building_income()
	if from_food == 0 and from_gold == 0 and from_wood == 0:
		return false
	food += from_food
	gold += from_gold
	wood += from_wood
	last_income_food = from_food
	last_income_gold = from_gold
	last_income_wood = from_wood
	last_income_note = "自动收获 +食%d +金%d +木%d" % [from_food, from_gold, from_wood]
	return true


## 回合末经营收入：基础食/金/木 + 存活经济建筑产出。
func apply_economy_income() -> void:
	var from_buildings_food := food_building_income()
	var from_buildings_gold := gold_building_income()
	var from_buildings_wood := wood_building_income()
	last_income_food = BASE_FOOD_INCOME + from_buildings_food
	last_income_gold = BASE_GOLD_INCOME + from_buildings_gold
	last_income_wood = BASE_WOOD_INCOME + from_buildings_wood
	food += last_income_food
	gold += last_income_gold
	wood += last_income_wood
	last_income_note = "回合收入 +食%d(+建筑%d) +金%d(+建筑%d) +木%d(+建筑%d)" % [
		last_income_food,
		from_buildings_food,
		last_income_gold,
		from_buildings_gold,
		last_income_wood,
		from_buildings_wood,
	]


## 胜局结算文案：先入账经营收入，再拼进结果条。
func settle_victory_with_economy_income(base_result: String) -> String:
	apply_economy_income()
	return "%s · %s" % [base_result, last_income_note]


## 去掉敌方机动单位（据点等建筑保留）。
func purge_enemy_mobile_units() -> void:
	var kept: Array[BoardEntity] = []
	for entity in entities:
		if entity == null:
			continue
		if entity.faction == Faction.ENEMY and not claims_cell(entity.def):
			continue
		kept.append(entity)
	entities = kept
	remove_dead_from_occupancy()


## 新回合准备：清敌军机动单位与己方旧机动单位，保留存活建筑；返回需重建小队的军事建筑。
func prepare_new_turn_buildings() -> Array[BoardEntity]:
	purge_enemy_mobile_units()
	var kept: Array[BoardEntity] = []
	var military: Array[BoardEntity] = []
	for entity in entities:
		if entity == null:
			continue
		if entity.faction == Faction.ENEMY:
			if entity.alive and claims_cell(entity.def):
				kept.append(entity)
			continue
		if not entity.alive:
			continue
		if claims_cell(entity.def):
			kept.append(entity)
			if ContentCatalog.is_military_producer(entity.def.kind):
				military.append(entity)
	entities = kept
	occupancy.clear()
	for entity in kept:
		if claims_cell(entity.def) and in_bounds(entity.cell):
			occupancy[entity.cell] = entity.id
	population = 0
	for entity in kept:
		if entity.faction != Faction.PLAYER:
			continue
		if entity.def.kind == EntityDef.Kind.TOWN_HALL:
			continue
		population += entity.def.population_cost
	## 村民占人口；军事花名册人口在重建 spawn 时再计入。
	population += villager_total()
	return military


func can_afford(def: EntityDef, extra_food: int = 0) -> bool:
	return (
		gold >= def.gold_cost
		and wood >= def.wood_cost
		and food >= def.food_cost + maxi(extra_food, 0)
	)


func can_build_kind(kind: EntityDef.Kind) -> bool:
	## 兵种不可单独建造；在军事建筑内招募。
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


func age_label() -> String:
	return "封建时代" if age >= Age.FEUDAL else "黑暗时代"


func can_age_up() -> bool:
	return age < Age.FEUDAL and gold >= AGE_UP_GOLD


func try_age_up() -> bool:
	if not can_age_up():
		return false
	gold -= AGE_UP_GOLD
	age = Age.FEUDAL
	return true


func try_spend(def: EntityDef, extra_population: int = 0, extra_food: int = 0) -> bool:
	if not can_build_kind(def.kind):
		return false
	if not can_afford(def, extra_food):
		return false
	var need_pop := def.population_cost + maxi(extra_population, 0)
	## 房屋等先按放置后的人口上限估算（bonus 在 spawn 后生效）。
	var cap := population_cap() + maxi(def.population_bonus, 0)
	if population + need_pop > cap:
		return false
	gold -= def.gold_cost
	wood -= def.wood_cost
	food -= def.food_cost + maxi(extra_food, 0)
	return true


func refund_spend(def: EntityDef, extra_food: int = 0) -> void:
	gold += def.gold_cost
	wood += def.wood_cost
	food += def.food_cost + maxi(extra_food, 0)


func count_living_enemy_army() -> int:
	## 存活敌方机动编制（不含前哨等建筑）。
	var n := 0
	for entity in living_of_faction(Faction.ENEMY):
		if entity.def == null or entity.def.is_building:
			continue
		n += 1
	return n


func count_living_raiders() -> int:
	## 兼容旧名：等同 count_living_enemy_army（混编后不再只计掠夺者）。
	return count_living_enemy_army()


## 导出存活己方建筑与机动单位，供远征跨节点携带。
## 建筑含剩余 HP / 花名册 / 派工；机动单位含剩余 HP 与站位。
func export_player_army_snapshot() -> Array:
	var living := living_of_faction(Faction.PLAYER)
	living.sort_custom(func(a: BoardEntity, b: BoardEntity) -> bool:
		var a_hall := 1 if a.def.kind == EntityDef.Kind.TOWN_HALL else 0
		var b_hall := 1 if b.def.kind == EntityDef.Kind.TOWN_HALL else 0
		if a_hall != b_hall:
			return a_hall > b_hall
		var a_build := 1 if claims_cell(a.def) else 0
		var b_build := 1 if claims_cell(b.def) else 0
		if a_build != b_build:
			return a_build > b_build
		return a.id < b.id
	)
	var entries: Array = []
	var reserved: Dictionary = {} # Vector2i -> true
	for entity in living:
		if claims_cell(entity.def):
			var cell := Vector2i(2, 0) if entity.def.kind == EntityDef.Kind.TOWN_HALL else entity.cell
			if entity.def.kind != EntityDef.Kind.TOWN_HALL:
				if not is_player_half(cell) or reserved.has(cell):
					cell = _nearest_free_player_cell(entity.pos, reserved)
			elif reserved.has(cell):
				cell = _nearest_free_player_cell(Vector2(2.5, 0.5), reserved)
			if cell.x < 0:
				continue
			reserved[cell] = true
			var roster_copy: Array = []
			for raw in entity.roster:
				roster_copy.append(int(raw))
			var unlocked_copy: Array = []
			for raw2 in entity.unlocked_kinds:
				unlocked_copy.append(int(raw2))
			entries.append({
				"kind": int(entity.def.kind),
				"cell_x": cell.x,
				"cell_y": cell.y,
				"hp": entity.hp,
				"roster": roster_copy,
				"unlocked_kinds": unlocked_copy,
				"assigned_villagers": int(entity.assigned_villagers),
			})
			continue
		## 机动单位：带世界坐标与残血，下一节点原样还原（不按花名册满员重置）。
		var mobile_pos := clamp_world_pos(entity.pos)
		if mobile_pos.y > float(PLAYER_MAX_ROW) + 0.95:
			mobile_pos.y = float(PLAYER_MAX_ROW) + 0.55
			mobile_pos = clamp_world_pos(mobile_pos)
		var mobile_cell := pos_to_cell(mobile_pos)
		entries.append({
			"kind": int(entity.def.kind),
			"cell_x": mobile_cell.x,
			"cell_y": mobile_cell.y,
			"pos_x": mobile_pos.x,
			"pos_y": mobile_pos.y,
			"hp": entity.hp,
		})
	## 闲置村民挂在快照元条目，还原时读出。
	entries.append({
		"meta": "villagers",
		"idle_villagers": int(idle_villagers),
	})
	return entries


func _nearest_free_player_cell(from_pos: Vector2, reserved: Dictionary) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_d := 1e9
	for y in range(PLAYER_MAX_ROW + 1):
		for x in COLS:
			var cell := Vector2i(x, y)
			if reserved.has(cell):
				continue
			var d := cell_center(cell).distance_squared_to(from_pos)
			if d < best_d:
				best_d = d
				best = cell
	return best


func enemy_army_spawned() -> bool:
	## 敌军编制已全部放出（队列空且见 AutoCombat.ARMY_SPAWNED_BIT）。
	return (spawned_wave_mask & AutoCombat.ARMY_SPAWNED_BIT) != 0


func all_waves_spawned() -> bool:
	## 兼容旧名：等同 enemy_army_spawned。
	return enemy_army_spawned()


func enemy_spawn_remaining() -> int:
	return enemy_spawn_queue.size()


## 经营/即时战中可建造与自动产兵（非结算）。
func is_buildable_phase() -> bool:
	return phase == Phase.ECONOMY or phase == Phase.DEPLOY or phase == Phase.BATTLE
