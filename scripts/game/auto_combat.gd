class_name AutoCombat
extends RefCounted
## 即时战：连续世界坐标移动；敌军按队列逐步刷出（适配玩家建筑逐步产兵）。


## 节点敌军规模基线（有限编制，分批出场而非开局堆满）。
## 编制随难度从矛兵演进到弓/弩/甲/骑/车混合。
## 难 0 更轻；难 1 可守；难 2–3 轻度加压；难 4+ 仍更难但已收（间隔≈0.63s、单次 1；编制/混编低于旧高压）。
const OUTPOST_RAIDERS_PER_OUTPOST := 4
const WAVE_ARMY_COUNT := 8
const OUTPOST_RAIDERS_CAP := 11
const WAVE_ARMY_CAP := 22
## 难 2–3：中间档；难 4（含）起才用后期刷兵加压（相对中间档仍更密）。
const MID_DIFFICULTY_THRESHOLD := 2
const LATE_DIFFICULTY_THRESHOLD := 4
## 进关即按间隔刷（无开局宽限）；基线间隔为玩家军事产兵 CD（1.25s）的 2/3 → 频率 +50%。
const ENEMY_SPAWN_GRACE := 0.0
const ENEMY_SPAWN_INTERVAL := 1.25 / 1.5
## 难 2–3：略收间隔（相对基线约 +20% 频率），仍单次 1。
const ENEMY_SPAWN_INTERVAL_MID := ENEMY_SPAWN_INTERVAL * 5.0 / 6.0
## 难 4+：再略收间隔（相对基线约 +33% 频率），仍单次 1（旧高压单次 2 已撤回）。
const ENEMY_SPAWN_INTERVAL_LATE := ENEMY_SPAWN_INTERVAL * 3.0 / 4.0
const ENEMY_SPAWN_BATCH := 1
const ENEMY_SPAWN_BATCH_MID := 1
const ENEMY_SPAWN_BATCH_LATE := 1
const ATTACK_INTERVAL := 0.48
const SEPARATION := 0.30
## spawned_wave_mask bit0：敌军编制已全部放出。
const ARMY_SPAWNED_BIT := 1


static func is_mid_spawn_pressure(difficulty: int) -> bool:
	var d := maxi(difficulty, 0)
	return d >= MID_DIFFICULTY_THRESHOLD and d < LATE_DIFFICULTY_THRESHOLD


static func is_late_spawn_pressure(difficulty: int) -> bool:
	return maxi(difficulty, 0) >= LATE_DIFFICULTY_THRESHOLD


static func enemy_spawn_interval(difficulty: int) -> float:
	if is_late_spawn_pressure(difficulty):
		return ENEMY_SPAWN_INTERVAL_LATE
	if is_mid_spawn_pressure(difficulty):
		return ENEMY_SPAWN_INTERVAL_MID
	return ENEMY_SPAWN_INTERVAL


static func enemy_spawn_batch(difficulty: int) -> int:
	if is_late_spawn_pressure(difficulty):
		return ENEMY_SPAWN_BATCH_LATE
	if is_mid_spawn_pressure(difficulty):
		return ENEMY_SPAWN_BATCH_MID
	return ENEMY_SPAWN_BATCH


static func outpost_raider_count(difficulty: int) -> int:
	## 难 0：4；难 1：5；难 2–3 轻度抬升；难 4+ 再抬但已收（封顶 11）。
	var d := maxi(difficulty, 0)
	var n := OUTPOST_RAIDERS_PER_OUTPOST
	if d <= 0:
		n = 4
	elif d == 1:
		n = 5
	elif d == 2:
		n = 8
	elif d == 3:
		n = 9
	elif d == 4:
		n = 9
	elif d <= 6:
		n = 10
	else:
		n = 11
	return clampi(n, 4, OUTPOST_RAIDERS_CAP)


static func wave_army_count(difficulty: int) -> int:
	## 难 0：矛潮 8；难 1：10；难 2–3 轻度抬升；难 4+ 再抬但已收（封顶 22）。
	var d := maxi(difficulty, 0)
	var n := WAVE_ARMY_COUNT
	if d <= 0:
		n = 8
	elif d == 1:
		n = 10
	elif d == 2:
		n = 16
	elif d == 3:
		n = 17
	elif d == 4:
		n = 18
	elif d <= 6:
		n = 20
	else:
		n = 22
	return clampi(n, 8, WAVE_ARMY_CAP)


## 难度 → 编制权重（AOE 兵种）。确定性按权重摊派，不掷骰。
static func enemy_roster_weights(difficulty: int) -> Array:
	var d := maxi(difficulty, 0)
	if d <= 1:
		return [{"kind": EntityDef.Kind.SPEARMAN, "w": 10}]
	if d == 2:
		## 难 2：仍以矛为主，少量弓；不叠甲。
		return [
			{"kind": EntityDef.Kind.SPEARMAN, "w": 8},
			{"kind": EntityDef.Kind.ARCHER, "w": 2},
		]
	if d == 3:
		## 难 3：引入甲但权重偏低，保持可过渡。
		return [
			{"kind": EntityDef.Kind.SPEARMAN, "w": 6},
			{"kind": EntityDef.Kind.ARCHER, "w": 3},
			{"kind": EntityDef.Kind.MAN_AT_ARMS, "w": 1},
		]
	if d == 4:
		## 难 4：弩/甲入场，溅射延后到难 5。
		return [
			{"kind": EntityDef.Kind.SPEARMAN, "w": 5},
			{"kind": EntityDef.Kind.ARCHER, "w": 3},
			{"kind": EntityDef.Kind.CROSSBOWMAN, "w": 2},
			{"kind": EntityDef.Kind.MAN_AT_ARMS, "w": 2},
		]
	if d == 5:
		## 难 5：轻量骑 + 投石机入场。
		return [
			{"kind": EntityDef.Kind.SPEARMAN, "w": 4},
			{"kind": EntityDef.Kind.ARCHER, "w": 2},
			{"kind": EntityDef.Kind.CROSSBOWMAN, "w": 2},
			{"kind": EntityDef.Kind.MAN_AT_ARMS, "w": 2},
			{"kind": EntityDef.Kind.HORSEMAN, "w": 1},
			{"kind": EntityDef.Kind.MANGONEL, "w": 1},
		]
	if d == 6:
		## 难 6：冲车入场；一窝蜂仍延后。
		return [
			{"kind": EntityDef.Kind.SPEARMAN, "w": 3},
			{"kind": EntityDef.Kind.ARCHER, "w": 2},
			{"kind": EntityDef.Kind.CROSSBOWMAN, "w": 2},
			{"kind": EntityDef.Kind.MAN_AT_ARMS, "w": 2},
			{"kind": EntityDef.Kind.HORSEMAN, "w": 2},
			{"kind": EntityDef.Kind.BATTERING_RAM, "w": 1},
			{"kind": EntityDef.Kind.MANGONEL, "w": 1},
		]
	if d == 7:
		return [
			{"kind": EntityDef.Kind.SPEARMAN, "w": 2},
			{"kind": EntityDef.Kind.ARCHER, "w": 1},
			{"kind": EntityDef.Kind.CROSSBOWMAN, "w": 2},
			{"kind": EntityDef.Kind.MAN_AT_ARMS, "w": 2},
			{"kind": EntityDef.Kind.HORSEMAN, "w": 2},
			{"kind": EntityDef.Kind.BATTERING_RAM, "w": 1},
			{"kind": EntityDef.Kind.MANGONEL, "w": 1},
			{"kind": EntityDef.Kind.NEST_OF_BEES, "w": 1},
		]
	## d >= 8：终局复杂混编（含溅射攻城，权重已收）。
	return [
		{"kind": EntityDef.Kind.SPEARMAN, "w": 1},
		{"kind": EntityDef.Kind.ARCHER, "w": 1},
		{"kind": EntityDef.Kind.CROSSBOWMAN, "w": 2},
		{"kind": EntityDef.Kind.MAN_AT_ARMS, "w": 2},
		{"kind": EntityDef.Kind.HORSEMAN, "w": 2},
		{"kind": EntityDef.Kind.BATTERING_RAM, "w": 2},
		{"kind": EntityDef.Kind.MANGONEL, "w": 2},
		{"kind": EntityDef.Kind.NEST_OF_BEES, "w": 1},
	]


## 按权重摊派 count 个兵种；最大余数法补齐，结果稳定可测。
static func build_enemy_kind_list(difficulty: int, count: int) -> Array:
	var out: Array = []
	var n := maxi(count, 0)
	if n <= 0:
		return out
	var weights: Array = enemy_roster_weights(difficulty)
	var total_w := 0
	for entry in weights:
		total_w += int(entry.get("w", 0))
	if total_w <= 0:
		for _i in n:
			out.append(EntityDef.Kind.SPEARMAN)
		return out
	var assigned := 0
	var remainders: Array = []
	for i in weights.size():
		var entry: Dictionary = weights[i]
		var w := int(entry.get("w", 0))
		var exact := float(n) * float(w) / float(total_w)
		var base_n := int(floor(exact))
		remainders.append({"i": i, "frac": exact - float(base_n), "kind": entry.get("kind")})
		for _j in base_n:
			out.append(entry.get("kind"))
			assigned += 1
	remainders.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if not is_equal_approx(float(a["frac"]), float(b["frac"])):
			return float(a["frac"]) > float(b["frac"])
		return int(a["i"]) < int(b["i"])
	)
	var idx := 0
	while assigned < n and not remainders.is_empty():
		out.append(remainders[idx % remainders.size()]["kind"])
		assigned += 1
		idx += 1
	## 近战靠前、远程/攻城靠后，便于据点旁近战先顶上。
	out.sort_custom(func(a, b) -> bool:
		return _roster_sort_key(a as EntityDef.Kind) < _roster_sort_key(b as EntityDef.Kind)
	)
	return out


static func _roster_sort_key(kind: EntityDef.Kind) -> int:
	match kind:
		EntityDef.Kind.SPEARMAN:
			return 0
		EntityDef.Kind.MAN_AT_ARMS:
			return 1
		EntityDef.Kind.HORSEMAN:
			return 2
		EntityDef.Kind.RAIDER:
			return 3
		EntityDef.Kind.ARCHER:
			return 4
		EntityDef.Kind.CROSSBOWMAN:
			return 5
		EntityDef.Kind.BATTERING_RAM:
			return 6
		EntityDef.Kind.MANGONEL:
			return 7
		EntityDef.Kind.NEST_OF_BEES:
			return 8
		_:
			return 9


## 兼容旧接口：仅对掠夺者做轻度终局缩放；混编主力不再叠加强化。
static func scaled_raider_def(base: EntityDef, difficulty: int) -> EntityDef:
	var d := maxi(difficulty, 0)
	if base == null or base.kind != EntityDef.Kind.RAIDER or d <= 5:
		return base
	var def := base.duplicate(true) as EntityDef
	var extra := d - 5
	def.max_hp = base.max_hp + extra
	def.attack = base.attack + int(extra / 3)
	return def


## 推进一帧即时战；返回本帧命中事件（供表现层震动/闪白/投掷物，不改结算时机）。
static func process_battle(state: MatchState, delta: float, _raider_def: EntityDef) -> Array:
	state.battle_time += delta
	state.battle_tick = int(floor(state.battle_time / 0.35))
	tick_enemy_spawns(state, delta)
	_tick_cooldowns(state, delta)
	var hits := _resolve_attacks(state)
	_resolve_moves(state, delta)
	state.remove_dead_from_occupancy()
	return hits


## 进关时准备敌军编制队列（不立刻上场）；战斗中由 tick_enemy_spawns 逐步放出。
## raider_def 保留签名兼容；实际按难度编制排队 AOE 兵种。
static func spawn_enemy_army(state: MatchState, _raider_def: EntityDef) -> void:
	prepare_enemy_spawn_queue(state)


## 构建待刷队列并重置计时；开局不生成活体敌军，计时从 0 起立刻进入间隔节奏。
static func prepare_enemy_spawn_queue(state: MatchState) -> void:
	state.enemy_spawn_queue.clear()
	state.enemy_spawn_accum = 0.0
	state.enemy_spawn_total = 0
	state.spawned_wave_mask &= ~ARMY_SPAWNED_BIT
	var difficulty := state.difficulty
	if state.run_is_final:
		difficulty = maxi(difficulty, 8)
	var kinds: Array = []
	if state.battle_goal == MatchState.BattleGoal.CLEAR_WAVES:
		kinds = build_enemy_kind_list(difficulty, wave_army_count(difficulty))
	else:
		var outpost_n := 0
		for outpost in state.living_of_faction(MatchState.Faction.ENEMY):
			if outpost.def != null and outpost.def.kind == EntityDef.Kind.OUTPOST:
				outpost_n += 1
		if outpost_n <= 0:
			kinds = build_enemy_kind_list(difficulty, wave_army_count(difficulty))
		else:
			## 按据点交替排队，避免某一据点先堆满。
			var per := outpost_raider_count(difficulty)
			var per_lists: Array = []
			for _i in outpost_n:
				per_lists.append(build_enemy_kind_list(difficulty, per))
			var max_len := 0
			for lst in per_lists:
				max_len = maxi(max_len, (lst as Array).size())
			for j in max_len:
				for lst in per_lists:
					var arr := lst as Array
					if j < arr.size():
						kinds.append(arr[j])
	for kind in kinds:
		state.enemy_spawn_queue.append(kind)
	state.enemy_spawn_total = state.enemy_spawn_queue.size()
	if state.enemy_spawn_total <= 0:
		state.spawned_wave_mask |= ARMY_SPAWNED_BIT


## 按间隔从队列放出敌军；返回本帧新刷数量。
## 按难度取间隔与 batch；难 4+ 间隔更短，单次仍 1（受队列剩余限制）。
static func tick_enemy_spawns(state: MatchState, delta: float) -> int:
	if (state.spawned_wave_mask & ARMY_SPAWNED_BIT) != 0:
		return 0
	if state.enemy_spawn_queue.is_empty():
		state.spawned_wave_mask |= ARMY_SPAWNED_BIT
		return 0
	var interval := enemy_spawn_interval(state.difficulty)
	var batch := enemy_spawn_batch(state.difficulty)
	state.enemy_spawn_accum += delta
	var spawned := 0
	while state.enemy_spawn_accum >= interval and not state.enemy_spawn_queue.is_empty():
		state.enemy_spawn_accum -= interval
		for _i in batch:
			if state.enemy_spawn_queue.is_empty():
				break
			_spawn_next_queued_enemy(state)
			spawned += 1
	if state.enemy_spawn_queue.is_empty():
		state.spawned_wave_mask |= ARMY_SPAWNED_BIT
	return spawned


## 测试/截图：立刻放完队列（跳过间隔）。
static func flush_enemy_spawn_queue(state: MatchState) -> void:
	while not state.enemy_spawn_queue.is_empty():
		_spawn_next_queued_enemy(state)
	state.spawned_wave_mask |= ARMY_SPAWNED_BIT
	state.enemy_spawn_accum = 0.0


static func _spawn_next_queued_enemy(state: MatchState) -> void:
	if state.enemy_spawn_queue.is_empty():
		return
	var kind := state.enemy_spawn_queue.pop_front() as EntityDef.Kind
	var released := state.enemy_spawn_total - state.enemy_spawn_queue.size() - 1
	var def := ContentCatalog.def_for_kind(kind)
	var outposts: Array = []
	for ent in state.living_of_faction(MatchState.Faction.ENEMY):
		if ent.def != null and ent.def.kind == EntityDef.Kind.OUTPOST:
			outposts.append(ent)
	if state.battle_goal == MatchState.BattleGoal.OUTPOSTS and not outposts.is_empty():
		var outpost: BoardEntity = outposts[released % outposts.size()]
		var local_i := int(released / outposts.size())
		var col := local_i % 4
		var row := int(local_i / 4)
		var offset := Vector2((float(col) - 1.5) * 0.38, -0.45 - float(row) * 0.42)
		var spawn_pos := state.clamp_world_pos(outpost.pos + offset)
		state.spawn_at_pos(def, MatchState.Faction.ENEMY, spawn_pos)
		return
	_spawn_map_slot(state, def, released, state.enemy_spawn_total)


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


static func _spawn_map_slot(state: MatchState, def: EntityDef, index: int, total: int) -> void:
	## 编制更大时加宽列数并收紧行距，避免堆出视野。
	var cols := 7 if total > 18 else (6 if total > 12 else 5)
	var row_gap := 0.32 if total > 18 else (0.38 if total > 12 else 0.45)
	var col := index % cols
	var row := int(index / cols)
	var x := 0.45 + float(col) * ((float(MatchState.COLS) - 0.9) / float(maxi(cols - 1, 1)))
	var y := float(MatchState.ROWS) - 0.50 - float(row) * row_gap
	var spawn_pos := state.clamp_world_pos(Vector2(x, y))
	state.spawn_at_pos(def, MatchState.Faction.ENEMY, spawn_pos)


static func _tick_cooldowns(state: MatchState, delta: float) -> void:
	for entity in state.living_entities():
		if entity.attack_cooldown > 0.0:
			entity.attack_cooldown = maxf(0.0, entity.attack_cooldown - delta)


static func _resolve_attacks(state: MatchState) -> Array:
	var hits: Array = []
	var actors := state.living_entities()
	actors.sort_custom(func(a: BoardEntity, b: BoardEntity) -> bool: return a.id < b.id)
	for actor in actors:
		if not actor.alive:
			continue
		## 无攻建筑（采矿营/房屋/墙等）跳过；主城/箭塔/城堡等按 attack 参战。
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
			var ranged := CombatHitJuice.is_ranged_attack(reach)
			target.take_damage(dmg)
			actor.attack_cooldown = ATTACK_INTERVAL
			hits.append({
				"attacker_id": actor.id,
				"target_id": target.id,
				"damage": dmg,
				"from": actor.pos,
				"to": target.pos,
				"ranged": ranged,
				"projectile": _projectile_kind(actor.def.kind),
				"splash": false,
			})
			_append_splash_hits(state, actor, target, hits)
	return hits


## 主目标命中后，对溅射半径内其他敌方造成 splash_ratio×attack（至少 1）。
static func _append_splash_hits(
	state: MatchState, actor: BoardEntity, primary: BoardEntity, hits: Array
) -> void:
	var radius := float(actor.def.splash_radius)
	if radius <= 0.0:
		return
	var ratio := float(actor.def.splash_ratio)
	if ratio <= 0.0:
		return
	var splash_dmg := maxi(1, int(round(float(actor.def.attack) * ratio)))
	var splash_targets: Array = []
	for other in state.living_entities():
		if other == null or not other.alive:
			continue
		if other.id == primary.id or other.faction == actor.faction:
			continue
		if primary.pos.distance_to(other.pos) <= radius + 0.05:
			splash_targets.append(other)
	splash_targets.sort_custom(func(a: BoardEntity, b: BoardEntity) -> bool: return a.id < b.id)
	for other in splash_targets:
		other.take_damage(splash_dmg)
		hits.append({
			"attacker_id": actor.id,
			"target_id": other.id,
			"damage": splash_dmg,
			"from": actor.pos,
			"to": other.pos,
			"ranged": false,
			"projectile": "",
			"splash": true,
		})


static func _projectile_kind(kind: EntityDef.Kind) -> String:
	match kind:
		EntityDef.Kind.ARROW_TOWER, EntityDef.Kind.ARCHER, EntityDef.Kind.CROSSBOWMAN, \
		EntityDef.Kind.KEEP:
			return "arrow"
		EntityDef.Kind.MANGONEL:
			return "stone"
		EntityDef.Kind.NEST_OF_BEES:
			return "rocket"
		EntityDef.Kind.TOWN_HALL:
			return "bolt"
		_:
			return "bolt"


static func _resolve_moves(state: MatchState, delta: float) -> void:
	var actors := state.living_entities()
	actors.sort_custom(func(a: BoardEntity, b: BoardEntity) -> bool: return a.id < b.id)
	for actor in actors:
		if not actor.alive:
			continue
		if actor.def.is_building or actor.def.move_speed <= 0:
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
