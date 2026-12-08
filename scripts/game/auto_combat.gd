class_name AutoCombat
extends RefCounted
## 自动战：连续世界坐标移动（类帝国时代），开战一次部署有限敌军，大军对冲。


## 开战一次刷入的敌军规模（有限兵力，战斗中不再刷新）。
const OUTPOST_RAIDERS_PER_OUTPOST := 7
const WAVE_ARMY_COUNT := 14
const ATTACK_INTERVAL := 0.48
const SEPARATION := 0.30
## spawned_wave_mask bit0：敌军已一次性部署完毕。
const ARMY_SPAWNED_BIT := 1


static func process_battle(state: MatchState, delta: float, _raider_def: EntityDef) -> void:
	state.battle_time += delta
	state.battle_tick = int(floor(state.battle_time / 0.35))
	_tick_cooldowns(state, delta)
	_resolve_attacks(state)
	_resolve_moves(state, delta)
	state.remove_dead_from_occupancy()


## 开战时一次性部署节点规模敌军；战斗中不再刷兵。
static func spawn_enemy_army(state: MatchState, raider_def: EntityDef) -> void:
	if (state.spawned_wave_mask & ARMY_SPAWNED_BIT) != 0:
		return
	state.spawned_wave_mask |= ARMY_SPAWNED_BIT
	if state.battle_goal == MatchState.BattleGoal.CLEAR_WAVES:
		_spawn_map_raiders(state, raider_def, WAVE_ARMY_COUNT)
		return
	var spawned_any := false
	for outpost in state.living_of_faction(MatchState.Faction.ENEMY):
		if outpost.def.kind != EntityDef.Kind.OUTPOST:
			continue
		spawned_any = true
		for j in OUTPOST_RAIDERS_PER_OUTPOST:
			var col := j % 4
			var row := int(j / 4)
			var offset := Vector2((float(col) - 1.5) * 0.38, -0.45 - float(row) * 0.42)
			var spawn_pos := state.clamp_world_pos(outpost.pos + offset)
			state.spawn_at_pos(raider_def, MatchState.Faction.ENEMY, spawn_pos)
	if not spawned_any:
		_spawn_map_raiders(state, raider_def, WAVE_ARMY_COUNT)


static func evaluate_result(state: MatchState) -> String:
	var halls := state.count_kind(EntityDef.Kind.TOWN_HALL, MatchState.Faction.PLAYER, true)
	if halls <= 0:
		return "失败：主城被毁"
	match state.battle_goal:
		MatchState.BattleGoal.CLEAR_WAVES:
			if state.enemy_army_spawned() and state.count_living_raiders() <= 0:
				return "胜利：敌军已歼灭"
		_:
			var outposts := state.count_kind(EntityDef.Kind.OUTPOST, MatchState.Faction.ENEMY, true)
			if outposts <= 0:
				return "胜利：据点已拆除"
	if state.battle_time >= MatchState.BATTLE_TIME_LIMIT:
		return ""
	return ""


static func _spawn_map_raiders(state: MatchState, raider_def: EntityDef, count: int) -> void:
	var cols := 5
	for j in count:
		var col := j % cols
		var row := int(j / cols)
		var x := 0.55 + float(col) * ((float(MatchState.COLS) - 1.1) / float(maxi(cols - 1, 1)))
		var y := float(MatchState.ROWS) - 0.55 - float(row) * 0.45
		var spawn_pos := state.clamp_world_pos(Vector2(x, y))
		state.spawn_at_pos(raider_def, MatchState.Faction.ENEMY, spawn_pos)


static func _tick_cooldowns(state: MatchState, delta: float) -> void:
	for entity in state.living_entities():
		if entity.attack_cooldown > 0.0:
			entity.attack_cooldown = maxf(0.0, entity.attack_cooldown - delta)


static func _resolve_attacks(state: MatchState) -> void:
	var actors := state.living_entities()
	actors.sort_custom(func(a: BoardEntity, b: BoardEntity) -> bool: return a.id < b.id)
	for actor in actors:
		if not actor.alive:
			continue
		if actor.def.kind == EntityDef.Kind.TOWN_HALL or actor.def.kind == EntityDef.Kind.OUTPOST:
			continue
		if actor.def.kind == EntityDef.Kind.GOLD_MINE:
			continue
		if actor.def.attack <= 0:
			continue
		if actor.attack_cooldown > 0.0:
			continue
		var target := _nearest_enemy(state, actor)
		if target == null:
			continue
		var reach := float(actor.def.attack_range)
		if actor.pos.distance_to(target.pos) <= reach + 0.05:
			var dmg := actor.def.attack
			if actor.def.kind == EntityDef.Kind.BATTERING_RAM and target.def.is_structure_target:
				dmg *= 2
			target.take_damage(dmg)
			actor.attack_cooldown = ATTACK_INTERVAL


static func _resolve_moves(state: MatchState, delta: float) -> void:
	var actors := state.living_entities()
	actors.sort_custom(func(a: BoardEntity, b: BoardEntity) -> bool: return a.id < b.id)
	for actor in actors:
		if not actor.alive:
			continue
		if actor.def.is_building or actor.def.move_speed <= 0:
			continue
		if actor.def.kind == EntityDef.Kind.TOWN_HALL or actor.def.kind == EntityDef.Kind.OUTPOST:
			continue
		if actor.def.kind == EntityDef.Kind.GOLD_MINE:
			continue
		var target := _nearest_enemy(state, actor)
		if target == null:
			continue
		var reach := float(actor.def.attack_range)
		var to_target := target.pos - actor.pos
		var dist := to_target.length()
		if dist <= reach * 0.92:
			continue
		if dist < 0.001:
			continue
		var dir := to_target / dist
		var step := float(actor.def.move_speed) * delta
		var desired := minf(step, dist - reach * 0.85)
		if desired <= 0.0:
			continue
		var next := actor.pos + dir * desired
		next = _apply_separation(state, actor, next)
		state.move_entity_world(actor, next)


static func _apply_separation(state: MatchState, actor: BoardEntity, proposed: Vector2) -> Vector2:
	var push := Vector2.ZERO
	for other in state.living_entities():
		if other.id == actor.id or not other.alive:
			continue
		if other.def.is_building:
			var d := proposed.distance_to(other.pos)
			if d < SEPARATION + 0.12 and d > 0.001:
				push += (proposed - other.pos).normalized() * ((SEPARATION + 0.12) - d)
			continue
		var d2 := proposed.distance_to(other.pos)
		if d2 < SEPARATION and d2 > 0.001:
			push += (proposed - other.pos).normalized() * (SEPARATION - d2)
	return proposed + push * 0.55


static func _nearest_enemy(state: MatchState, actor: BoardEntity) -> BoardEntity:
	var prefer_structures := actor.def.kind == EntityDef.Kind.BATTERING_RAM
	var best: BoardEntity = null
	var best_dist := 1e9
	var best_structure: BoardEntity = null
	var best_structure_dist := 1e9
	for other in state.living_entities():
		if other.faction == actor.faction:
			continue
		var dist := actor.pos.distance_squared_to(other.pos)
		if prefer_structures and other.def.is_structure_target:
			if dist < best_structure_dist or (
				is_equal_approx(dist, best_structure_dist)
				and other.id < (best_structure.id if best_structure else 1 << 30)
			):
				best_structure = other
				best_structure_dist = dist
		if dist < best_dist or (is_equal_approx(dist, best_dist) and other.id < (best.id if best else 1 << 30)):
			best = other
			best_dist = dist
	if prefer_structures and best_structure != null:
		return best_structure
	return best
