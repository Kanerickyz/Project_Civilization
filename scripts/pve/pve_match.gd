class_name PveMatch
extends RefCounted
## 最小 PvE 据点原型：经营（金+木、建筑）→ 部署 → 自动战。

const TacticalBoardScript := preload("res://scripts/units/tactical_board.gd")
const TacticalUnitInstanceScript := preload("res://scripts/units/tactical_unit_instance.gd")
const TacticalFactionScript := preload("res://scripts/units/tactical_faction.gd")
const GridMathScript := preload("res://scripts/units/grid_math.gd")

const OUTPOST_PATH := "res://resources/units/outpost.tres"
const SOLDIER_PATH := "res://resources/units/pve_soldier.tres"
const MINE_PATH := "res://resources/units/pve_mine.tres"
const TOWER_PATH := "res://resources/units/pve_tower.tres"
const ENEMY_GRUNT_PATH := "res://resources/units/skeleton_soldier.tres"

const START_GOLD := 12
const START_WOOD := 4
const BASE_GOLD_INCOME := 3
const BASE_WOOD_INCOME := 1
const MINE_GOLD_BONUS := 3
const SOLDIER_GOLD := 5
const SOLDIER_WOOD := 0
const MINE_GOLD := 4
const MINE_WOOD := 2
const TOWER_GOLD := 5
const TOWER_WOOD := 1
const POP_CAP := 4
const BUILDING_CAP := 3
const MAX_ROUNDS := 5
const BATTLE_TICKS := 10
## 竖屏俯视：上方敌方据点（y 小），下方己方半场。
const OUTPOST_CELLS: Array[Vector2i] = [Vector2i(1, 1), Vector2i(4, 1)]
const PVE_WIDTH := 6
const PVE_HEIGHT := 10

enum Phase { ECONOMY, DEPLOY, BATTLE, RESULT }
enum ResultKind { NONE, WIN_OUTPOSTS, WIN_SURVIVE, LOSE }

var board: TacticalBoard
var phase: Phase = Phase.ECONOMY
var result: ResultKind = ResultKind.NONE
var round_index: int = 1
var gold: int = START_GOLD
var wood: int = START_WOOD
var log_line: String = ""
## 备战席：已购买未上板的定义路径（单位或建筑）。
var bench: Array[String] = []
var _soldier_def: TacticalUnitDef
var _mine_def: TacticalUnitDef
var _tower_def: TacticalUnitDef
var _outpost_def: TacticalUnitDef
var _grunt_def: TacticalUnitDef
var _battle_tick: int = 0


func setup(width: int = PVE_WIDTH, height: int = PVE_HEIGHT) -> void:
	_soldier_def = load(SOLDIER_PATH) as TacticalUnitDef
	_mine_def = load(MINE_PATH) as TacticalUnitDef
	_tower_def = load(TOWER_PATH) as TacticalUnitDef
	_outpost_def = load(OUTPOST_PATH) as TacticalUnitDef
	_grunt_def = load(ENEMY_GRUNT_PATH) as TacticalUnitDef
	var w := width if width > 0 else PVE_WIDTH
	var h := height if height > 0 else PVE_HEIGHT
	board = TacticalBoardScript.new()
	board.setup(w, h)
	_place_outposts()
	gold = START_GOLD
	wood = START_WOOD
	round_index = 1
	phase = Phase.ECONOMY
	result = ResultKind.NONE
	bench.clear()
	log_line = "经营：买斧兵/金矿/箭塔，再进入部署"
	_emit_board()


func living_outposts() -> Array[TacticalUnitInstance]:
	var out: Array[TacticalUnitInstance] = []
	for u in board.living_units():
		if _is_outpost(u):
			out.append(u)
	return out


func living_players() -> Array[TacticalUnitInstance]:
	var out: Array[TacticalUnitInstance] = []
	for u in board.living_units():
		if u.faction == TacticalFactionScript.Id.PLAYER:
			out.append(u)
	return out


func living_enemy_grunts() -> Array[TacticalUnitInstance]:
	var out: Array[TacticalUnitInstance] = []
	for u in board.living_units():
		if u.faction == TacticalFactionScript.Id.OPPONENT and not _is_outpost(u):
			out.append(u)
	return out


## 可作战的己方（斧兵+箭塔）；纯金矿不算。
func living_combat_players() -> Array[TacticalUnitInstance]:
	var out: Array[TacticalUnitInstance] = []
	for u in living_players():
		if _is_mine(u):
			continue
		out.append(u)
	return out


func population_used() -> int:
	var n := 0
	for u in living_players():
		if _is_soldier(u):
			n += 1
	for path in bench:
		if path == SOLDIER_PATH:
			n += 1
	return n


func buildings_used() -> int:
	var n := 0
	for u in living_players():
		if _is_building(u):
			n += 1
	for path in bench:
		if path == MINE_PATH or path == TOWER_PATH:
			n += 1
	return n


func gold_income_preview() -> int:
	var g := BASE_GOLD_INCOME
	for u in living_players():
		if _is_mine(u):
			g += MINE_GOLD_BONUS
	for path in bench:
		if path == MINE_PATH:
			g += MINE_GOLD_BONUS
	return g


func wood_income_preview() -> int:
	return BASE_WOOD_INCOME


func can_buy_soldier() -> bool:
	if phase != Phase.ECONOMY:
		return false
	if gold < SOLDIER_GOLD or wood < SOLDIER_WOOD:
		return false
	return population_used() < POP_CAP


func can_buy_mine() -> bool:
	if phase != Phase.ECONOMY:
		return false
	if gold < MINE_GOLD or wood < MINE_WOOD:
		return false
	return buildings_used() < BUILDING_CAP


func can_buy_tower() -> bool:
	if phase != Phase.ECONOMY:
		return false
	if gold < TOWER_GOLD or wood < TOWER_WOOD:
		return false
	return buildings_used() < BUILDING_CAP


func buy_soldier() -> bool:
	if not can_buy_soldier():
		log_line = "无法买斧兵（金/木或人口不足）"
		return false
	gold -= SOLDIER_GOLD
	wood -= SOLDIER_WOOD
	bench.append(SOLDIER_PATH)
	log_line = "购买斧兵 · 备战 %d · 金 %d 木 %d" % [bench.size(), gold, wood]
	return true


func buy_mine() -> bool:
	if not can_buy_mine():
		log_line = "无法买金矿（资源或建筑位不足）"
		return false
	gold -= MINE_GOLD
	wood -= MINE_WOOD
	bench.append(MINE_PATH)
	log_line = "购买金矿（下回合起 +%d 金）· 金 %d 木 %d" % [MINE_GOLD_BONUS, gold, wood]
	return true


func buy_tower() -> bool:
	if not can_buy_tower():
		log_line = "无法买箭塔（资源或建筑位不足）"
		return false
	gold -= TOWER_GOLD
	wood -= TOWER_WOOD
	bench.append(TOWER_PATH)
	log_line = "购买箭塔 · 备战 %d · 金 %d 木 %d" % [bench.size(), gold, wood]
	return true


func begin_deploy() -> bool:
	if phase != Phase.ECONOMY:
		return false
	if bench.is_empty() and living_combat_players().is_empty():
		log_line = "至少买 1 名斧兵或箭塔再部署"
		return false
	phase = Phase.DEPLOY
	log_line = "部署：点下方半场放下备战席（单位/建筑）"
	return true


func is_player_deploy_cell(cell: Vector2i) -> bool:
	if board == null:
		return false
	if not GridMathScript.in_bounds(cell, board.grid_width, board.grid_height):
		return false
	if cell.y < int(board.grid_height / 2):
		return false
	return board.is_passable(cell)


func player_deploy_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if board == null:
		return out
	var mid := int(board.grid_height / 2)
	for gy in range(mid, board.grid_height):
		for gx in range(board.grid_width):
			var cell := Vector2i(gx, gy)
			if board.is_passable(cell) and board.unit_at(cell) == null:
				out.append(cell)
	return out


func try_deploy_at(cell: Vector2i) -> bool:
	if phase != Phase.DEPLOY:
		return false
	if bench.is_empty():
		log_line = "备战席已空 · 可开始自动战"
		return false
	if not is_player_deploy_cell(cell):
		log_line = "只能部署在下方己方半场"
		return false
	if not board.is_passable(cell) or board.unit_at(cell) != null:
		log_line = "该格不可部署"
		return false
	var path: String = bench.pop_front()
	var def := load(path) as TacticalUnitDef
	if def == null:
		def = _soldier_def
	board.add_unit(
		TacticalUnitInstanceScript.new(def, TacticalFactionScript.Id.PLAYER, cell)
	)
	log_line = "部署 %s 于 (%d,%d) · 备战剩 %d" % [def.display_name, cell.x, cell.y, bench.size()]
	return true


func begin_battle() -> bool:
	if phase != Phase.DEPLOY:
		return false
	if not bench.is_empty():
		log_line = "请先把备战席全部放下"
		return false
	if living_combat_players().is_empty():
		log_line = "场上需要斧兵或箭塔才能开战"
		return false
	phase = Phase.BATTLE
	_battle_tick = 0
	_spawn_wave_for_round()
	log_line = "自动战开始 · 第 %d 回合波次" % round_index
	return true


func advance_battle_tick() -> bool:
	if phase != Phase.BATTLE:
		return false
	_battle_tick += 1
	_auto_act_side(TacticalFactionScript.Id.PLAYER)
	_auto_act_side(TacticalFactionScript.Id.OPPONENT)
	if _check_end_after_tick():
		return false
	if _battle_tick >= BATTLE_TICKS:
		_finish_battle_round()
		return false
	log_line = "自动战拍 %d/%d · 据点 %d · 敌兵 %d" % [
		_battle_tick,
		BATTLE_TICKS,
		living_outposts().size(),
		living_enemy_grunts().size(),
	]
	return true


func status_text() -> String:
	match phase:
		Phase.ECONOMY:
			return "经营 · 回合 %d/%d" % [round_index, MAX_ROUNDS]
		Phase.DEPLOY:
			return "部署 · 回合 %d/%d" % [round_index, MAX_ROUNDS]
		Phase.BATTLE:
			return "自动战 · 拍 %d/%d" % [_battle_tick, BATTLE_TICKS]
		Phase.RESULT:
			match result:
				ResultKind.WIN_OUTPOSTS:
					return "胜利 · 据点已拔除"
				ResultKind.WIN_SURVIVE:
					return "胜利 · 撑过 %d 回合" % MAX_ROUNDS
				ResultKind.LOSE:
					return "失败 · 作战单位覆灭"
				_:
					return "结束"
		_:
			return "?"


func economy_hint() -> String:
	return "金 %d（+%d）木 %d（+%d）· 人口 %d/%d · 建筑 %d/%d" % [
		gold,
		gold_income_preview(),
		wood,
		wood_income_preview(),
		population_used(),
		POP_CAP,
		buildings_used(),
		BUILDING_CAP,
	]


func _place_outposts() -> void:
	for cell in OUTPOST_CELLS:
		if cell.x >= board.grid_width or cell.y >= board.grid_height:
			continue
		board.add_unit(
			TacticalUnitInstanceScript.new(
				_outpost_def, TacticalFactionScript.Id.OPPONENT, cell
			)
		)


func _is_outpost(u: TacticalUnitInstance) -> bool:
	return u != null and u.def != null and u.def.id == "outpost"


func _is_mine(u: TacticalUnitInstance) -> bool:
	return u != null and u.def != null and u.def.id == "pve_mine"


func _is_tower(u: TacticalUnitInstance) -> bool:
	return u != null and u.def != null and u.def.id == "pve_tower"


func _is_soldier(u: TacticalUnitInstance) -> bool:
	return u != null and u.def != null and u.def.id == "pve_soldier"


func _is_building(u: TacticalUnitInstance) -> bool:
	return _is_mine(u) or _is_tower(u)


func _spawn_wave_for_round() -> void:
	var count := mini(1 + (round_index - 1), 3)
	var posts := living_outposts()
	if posts.is_empty():
		return
	var spawned := 0
	for i in range(count):
		var post: TacticalUnitInstance = posts[i % posts.size()]
		var cell := _find_spawn_near(post.cell)
		if cell.x < 0:
			continue
		board.add_unit(
			TacticalUnitInstanceScript.new(
				_grunt_def, TacticalFactionScript.Id.OPPONENT, cell
			)
		)
		spawned += 1
	log_line = "波次：据点出兵 %d" % spawned


func _find_spawn_near(origin: Vector2i) -> Vector2i:
	var offsets: Array[Vector2i] = [
		Vector2i(-1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, -1),
		Vector2i(-1, 1), Vector2i(1, 0), Vector2i(1, -1), Vector2i(1, 1),
	]
	for off in offsets:
		var cell := origin + off
		if not board.is_present(cell):
			continue
		if not board.is_passable(cell):
			continue
		if board.unit_at(cell) != null:
			continue
		return cell
	return Vector2i(-1, -1)


func _auto_act_side(side: TacticalFaction.Id) -> void:
	var actors: Array[TacticalUnitInstance] = []
	for u in board.living_units():
		if u.faction != side:
			continue
		if _is_outpost(u) or _is_mine(u):
			continue
		actors.append(u)
	for u in actors:
		if not u.is_alive():
			continue
		var target := _nearest_enemy(u)
		if target == null:
			continue
		var dist := GridMathScript.chebyshev(u.cell, target.cell)
		var atk_range := u.def.attack_range if u.def != null else 1
		if dist <= atk_range and dist > 0:
			board.apply_damage(target, u.effective_attack(), u)
			continue
		# 箭塔等静止建筑：射程外不移动。
		if u.def != null and u.def.move_range <= 0:
			continue
		_step_toward(u, target.cell)


func _nearest_enemy(u: TacticalUnitInstance) -> TacticalUnitInstance:
	var best: TacticalUnitInstance = null
	var best_d := 999
	for other in board.living_units():
		if other.faction == u.faction:
			continue
		var d := GridMathScript.chebyshev(u.cell, other.cell)
		if d < best_d:
			best_d = d
			best = other
	return best


func _step_toward(u: TacticalUnitInstance, goal: Vector2i) -> void:
	var path: Array[Vector2i] = board.shortest_path(u.cell, goal, 8, u)
	if path.size() < 2:
		var step := _greedy_step(u, goal)
		if step.x >= 0:
			u.cell = step
			board.changed.emit()
		return
	var nxt: Vector2i = path[1]
	if board.unit_at(nxt) != null:
		return
	u.cell = nxt
	board.changed.emit()


func _greedy_step(u: TacticalUnitInstance, goal: Vector2i) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_d := GridMathScript.chebyshev(u.cell, goal)
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			if dx == 0 and dy == 0:
				continue
			var cell := Vector2i(u.cell.x + dx, u.cell.y + dy)
			if not board.is_passable(cell):
				continue
			if board.unit_at(cell) != null:
				continue
			var d := GridMathScript.chebyshev(cell, goal)
			if d < best_d:
				best_d = d
				best = cell
	return best


func _check_end_after_tick() -> bool:
	if living_outposts().is_empty():
		phase = Phase.RESULT
		result = ResultKind.WIN_OUTPOSTS
		log_line = "胜利：所有据点被拆除"
		return true
	if living_combat_players().is_empty():
		phase = Phase.RESULT
		result = ResultKind.LOSE
		log_line = "失败：作战单位全灭"
		return true
	return false


func _finish_battle_round() -> void:
	var kept: Array[TacticalUnitInstance] = []
	for u in board.units:
		if not u.is_alive():
			continue
		if u.faction == TacticalFactionScript.Id.OPPONENT and not _is_outpost(u):
			continue
		kept.append(u)
	board.units.clear()
	for u in kept:
		board.units.append(u)
	_emit_board()
	if living_outposts().is_empty():
		phase = Phase.RESULT
		result = ResultKind.WIN_OUTPOSTS
		log_line = "胜利：据点已拔除"
		return
	if round_index >= MAX_ROUNDS:
		phase = Phase.RESULT
		result = ResultKind.WIN_SURVIVE
		log_line = "胜利：撑过 %d 回合" % MAX_ROUNDS
		return
	round_index += 1
	var g_gain := _collect_gold_income()
	var w_gain := BASE_WOOD_INCOME
	gold += g_gain
	wood += w_gain
	phase = Phase.ECONOMY
	log_line = "回合 %d：收入 金+%d 木+%d · 金 %d 木 %d" % [
		round_index, g_gain, w_gain, gold, wood
	]


func _collect_gold_income() -> int:
	var g := BASE_GOLD_INCOME
	for u in living_players():
		if _is_mine(u):
			g += MINE_GOLD_BONUS
	return g


func _emit_board() -> void:
	if board != null:
		board.changed.emit()
