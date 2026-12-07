class_name AutoCombat
extends RefCounted
## 自动战：连续世界坐标移动（类帝国时代），按攻击距离交战，据点/地图波次刷敌。


## 波次触发时间（秒）
const WAVE_TIMES: PackedFloat32Array = [0.8, 3.0, 6.0, 10.0]
const WAVE_COUNTS: PackedInt32Array = [1, 1, 2, 2]
const ATTACK_INTERVAL := 0.55
const SEPARATION := 0.42


static func process_battle(state: MatchState, delta: float, raider_def: EntityDef) -> void:
	state.battle_time += delta
	state.battle_tick = int(floor(state.battle_time / 0.35))
	_spawn_waves(state, raider_def)
	_tick_cooldowns(state, delta)
	_resolve_attacks(state)
	_resolve_moves(state, delta)
	state.remove_dead_from_occupancy()


static func evaluate_result(state: MatchState) -> String:
	var halls := state.count_kind(EntityDef.Kind.TOWN_HALL, MatchState.Faction.PLAYER, true)
	if halls <= 0:
		return "失败：主城被毁"
	match state.battle_goal:
		MatchState.BattleGoal.CLEAR_WAVES:
			if state.all_waves_spawned() and state.count_living_raiders() <= 0:
				return "胜利：波次已清空"
		_:
			var outposts := state.count_kind(EntityDef.Kind.OUTPOST, MatchState.Faction.ENEMY, true)
			if outposts <= 0:
				return "胜利：据点已拆除"
	if state.battle_time >= MatchState.BATTLE_TIME_LIMIT:
		return ""
	return ""


static func _spawn_waves(state: MatchState, raider_def: EntityDef) -> void:
	for i in WAVE_TIMES.size():
		var bit := 1 << i
		if (state.spawned_wave_mask & bit) != 0:
			continue
		if state.battle_time + 0.0001 < WAVE_TIMES[i]:
			continue
		state.spawned_wave_mask |= bit
		var count := int(WAVE_COUNTS[i])
		if state.battle_goal == MatchState.BattleGoal.CLEAR_WAVES:
			_spawn_map_raiders(state, raider_def, count)
			continue
		var spawned_any := false
		for outpost in state.living_of_faction(MatchState.Faction.ENEMY):
			if outpost.def.kind != EntityDef.Kind.OUTPOST:
				continue
			spawned_any = true
			for j in count:
				var offset := Vector2((j - 0.5) * 0.35, -0.55 - float(j) * 0.15)
				var spawn_pos := state.clamp_world_pos(outpost.pos + offset)
				state.spawn_at_pos(raider_def, MatchState.Faction.ENEMY, spawn_pos)
		if not spawned_any:
			_spawn_map_raiders(state, raider_def, count)


static func _spawn_map_raiders(state: MatchState, raider_def: EntityDef, count: int) -> void:
	for j in count:
		var x := 1.2 + float(j) * 1.1
		var spawn_pos := state.clamp_world_pos(Vector2(x, float(MatchState.ROWS) - 0.7))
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
			target.take_damage(actor.def.attack)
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
			if d < SEPARATION + 0.15 and d > 0.001:
				push += (proposed - other.pos).normalized() * ((SEPARATION + 0.15) - d)
			continue
		var d2 := proposed.distance_to(other.pos)
		if d2 < SEPARATION and d2 > 0.001:
			push += (proposed - other.pos).normalized() * (SEPARATION - d2)
	return proposed + push * 0.65


static func _nearest_enemy(state: MatchState, actor: BoardEntity) -> BoardEntity:
	var best: BoardEntity = null
	var best_dist := 1e9
	for other in state.living_entities():
		if other.faction == actor.faction:
			continue
		var dist := actor.pos.distance_squared_to(other.pos)
		if dist < best_dist or (is_equal_approx(dist, best_dist) and other.id < (best.id if best else 1 << 30)):
			best = other
			best_dist = dist
	return best
