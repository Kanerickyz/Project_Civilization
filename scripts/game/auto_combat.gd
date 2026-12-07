class_name AutoCombat
extends RefCounted
## 平面格自动战：每 tick 移近目标或攻击，并按波次刷敌。


const WAVE_TICKS: PackedInt32Array = [2, 8, 16, 28]
const WAVE_COUNTS: PackedInt32Array = [1, 1, 2, 2]


static func manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


static func step_battle(state: MatchState, raider_def: EntityDef) -> void:
	state.battle_tick += 1
	_spawn_waves(state, raider_def)
	_resolve_attacks_and_moves(state)
	state.remove_dead_from_occupancy()


static func evaluate_result(state: MatchState) -> String:
	var outposts := state.count_kind(EntityDef.Kind.OUTPOST, MatchState.Faction.ENEMY, true)
	var halls := state.count_kind(EntityDef.Kind.TOWN_HALL, MatchState.Faction.PLAYER, true)
	if outposts <= 0:
		return "胜利：两座据点已拆除"
	if halls <= 0:
		return "失败：主城被毁"
	if state.battle_tick >= MatchState.BATTLE_TICK_LIMIT:
		return ""
	return ""


static func _spawn_waves(state: MatchState, raider_def: EntityDef) -> void:
	var wave_index := -1
	for i in WAVE_TICKS.size():
		if state.battle_tick == WAVE_TICKS[i]:
			wave_index = i
			break
	if wave_index < 0:
		return
	var count := int(WAVE_COUNTS[wave_index])
	for outpost in state.living_of_faction(MatchState.Faction.ENEMY):
		if outpost.def.kind != EntityDef.Kind.OUTPOST:
			continue
		for _i in count:
			var spawn_cell := _find_spawn_near(state, outpost.cell)
			if spawn_cell.x < 0:
				break
			state.spawn(raider_def, MatchState.Faction.ENEMY, spawn_cell)


static func _find_spawn_near(state: MatchState, origin: Vector2i) -> Vector2i:
	var candidates: Array[Vector2i] = [
		origin + Vector2i(0, -1),
		origin + Vector2i(-1, 0),
		origin + Vector2i(1, 0),
		origin + Vector2i(0, 1),
		origin + Vector2i(-1, -1),
		origin + Vector2i(1, -1),
	]
	for cell in candidates:
		if state.in_bounds(cell) and not state.occupancy.has(cell):
			return cell
	return Vector2i(-1, -1)


static func _resolve_attacks_and_moves(state: MatchState) -> void:
	var actors := state.living_entities()
	actors.sort_custom(func(a: BoardEntity, b: BoardEntity) -> bool: return a.id < b.id)
	for actor in actors:
		if not actor.alive:
			continue
		if actor.def.kind == EntityDef.Kind.TOWN_HALL or actor.def.kind == EntityDef.Kind.OUTPOST:
			continue
		if actor.def.kind == EntityDef.Kind.GOLD_MINE:
			continue
		var target := _nearest_enemy(state, actor)
		if target == null:
			continue
		var dist := manhattan(actor.cell, target.cell)
		if dist <= actor.def.attack_range:
			target.take_damage(actor.def.attack)
			continue
		if actor.def.is_building or actor.def.move_speed <= 0:
			continue
		var step := _step_toward(state, actor.cell, target.cell)
		if step.x >= 0:
			state.move_entity(actor, step)


static func _nearest_enemy(state: MatchState, actor: BoardEntity) -> BoardEntity:
	var best: BoardEntity = null
	var best_dist := 9999
	for other in state.living_entities():
		if other.faction == actor.faction:
			continue
		var dist := manhattan(actor.cell, other.cell)
		if dist < best_dist or (dist == best_dist and other.id < (best.id if best else 1 << 30)):
			best = other
			best_dist = dist
	return best


static func _step_toward(state: MatchState, from_cell: Vector2i, to_cell: Vector2i) -> Vector2i:
	var deltas: Array[Vector2i] = [
		Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)
	]
	deltas.sort_custom(
		func(a: Vector2i, b: Vector2i) -> bool:
			return manhattan(from_cell + a, to_cell) < manhattan(from_cell + b, to_cell)
	)
	for delta in deltas:
		var next := from_cell + delta
		if state.in_bounds(next) and not state.occupancy.has(next):
			return next
	return Vector2i(-1, -1)
