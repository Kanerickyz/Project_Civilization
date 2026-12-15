class_name AutoCombat
extends RefCounted
## 自动战：连续世界坐标移动（类帝国时代），开战一次部署有限敌军，大军对冲。


## 开战一次刷入的敌军规模基线（有限兵力）。
## 编制随难度从矛兵演进到弓/弩/甲/骑/车混合；人数与编制强度匹配：
## 早期低质可略多，后期强兵混合控数量（不再靠人数陡升）。
const OUTPOST_RAIDERS_PER_OUTPOST := 7
const WAVE_ARMY_COUNT := 14
const OUTPOST_RAIDERS_CAP := 8
const WAVE_ARMY_CAP := 16
const ATTACK_INTERVAL := 0.48
const SEPARATION := 0.30
## spawned_wave_mask bit0：敌军已一次性部署完毕。
const ARMY_SPAWNED_BIT := 1


static func outpost_raider_count(difficulty: int) -> int:
	## 早期低质略多；中期混编制略收；终局强兵控数量（封顶 8）。
	var d := maxi(difficulty, 0)
	var n := OUTPOST_RAIDERS_PER_OUTPOST
	if d <= 1:
		n = 7
	elif d == 2:
		n = 6
	elif d <= 4:
		n = 5
	elif d <= 6:
		n = 6
	else:
		n = 7
	return clampi(n, 4, OUTPOST_RAIDERS_CAP)


static func wave_army_count(difficulty: int) -> int:
	## 早期矛兵潮约 14；中期混编收一点；终局强混编约 14（封顶 16）。
	var d := maxi(difficulty, 0)
	var n := WAVE_ARMY_COUNT
	if d <= 1:
		n = 14
	elif d == 2:
		n = 13
	elif d <= 4:
		n = 11
	elif d <= 6:
		n = 12
	else:
		n = 14
	return clampi(n, 8, WAVE_ARMY_CAP)


## 难度 → 编制权重（AOE 兵种）。确定性按权重摊派，不掷骰。
static func enemy_roster_weights(difficulty: int) -> Array:
	var d := maxi(difficulty, 0)
	if d <= 1:
		return [{"kind": EntityDef.Kind.SPEARMAN, "w": 10}]
	if d == 2:
		return [
			{"kind": EntityDef.Kind.SPEARMAN, "w": 7},
			{"kind": EntityDef.Kind.ARCHER, "w": 3},
		]
	if d == 3:
		return [
			{"kind": EntityDef.Kind.SPEARMAN, "w": 5},
			{"kind": EntityDef.Kind.ARCHER, "w": 3},
			{"kind": EntityDef.Kind.MAN_AT_ARMS, "w": 2},
		]
	if d == 4:
		return [
			{"kind": EntityDef.Kind.SPEARMAN, "w": 4},
			{"kind": EntityDef.Kind.ARCHER, "w": 2},
			{"kind": EntityDef.Kind.CROSSBOWMAN, "w": 2},
			{"kind": EntityDef.Kind.MAN_AT_ARMS, "w": 2},
		]
	if d == 5:
		return [
			{"kind": EntityDef.Kind.SPEARMAN, "w": 3},
			{"kind": EntityDef.Kind.ARCHER, "w": 2},
			{"kind": EntityDef.Kind.CROSSBOWMAN, "w": 2},
			{"kind": EntityDef.Kind.MAN_AT_ARMS, "w": 2},
			{"kind": EntityDef.Kind.HORSEMAN, "w": 2},
		]
	if d == 6:
		return [
			{"kind": EntityDef.Kind.SPEARMAN, "w": 2},
			{"kind": EntityDef.Kind.ARCHER, "w": 2},
			{"kind": EntityDef.Kind.CROSSBOWMAN, "w": 2},
			{"kind": EntityDef.Kind.MAN_AT_ARMS, "w": 2},
			{"kind": EntityDef.Kind.HORSEMAN, "w": 2},
			{"kind": EntityDef.Kind.BATTERING_RAM, "w": 1},
		]
	if d == 7:
		return [
			{"kind": EntityDef.Kind.SPEARMAN, "w": 2},
			{"kind": EntityDef.Kind.ARCHER, "w": 1},
			{"kind": EntityDef.Kind.CROSSBOWMAN, "w": 2},
			{"kind": EntityDef.Kind.MAN_AT_ARMS, "w": 2},
			{"kind": EntityDef.Kind.HORSEMAN, "w": 3},
			{"kind": EntityDef.Kind.BATTERING_RAM, "w": 1},
		]
	## d >= 8：终局复杂混编。
	return [
		{"kind": EntityDef.Kind.SPEARMAN, "w": 1},
		{"kind": EntityDef.Kind.ARCHER, "w": 1},
		{"kind": EntityDef.Kind.CROSSBOWMAN, "w": 2},
		{"kind": EntityDef.Kind.MAN_AT_ARMS, "w": 2},
		{"kind": EntityDef.Kind.HORSEMAN, "w": 3},
		{"kind": EntityDef.Kind.BATTERING_RAM, "w": 2},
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


## 推进一帧自动战；返回本帧命中事件（供表现层震动/闪白/投掷物，不改结算时机）。
static func process_battle(state: MatchState, delta: float, _raider_def: EntityDef) -> Array:
	state.battle_time += delta
	state.battle_tick = int(floor(state.battle_time / 0.35))
	_tick_cooldowns(state, delta)
	var hits := _resolve_attacks(state)
	if state.survivor_mode:
		_collect_survivor_kills(state)
		_tick_survivor_spawns(state, delta)
	_resolve_moves(state, delta)
	state.remove_dead_from_occupancy()
	return hits


## 开战时一次性部署节点规模敌军；战斗中不再刷兵。
## 幸存者模式跳过：改由 _tick_survivor_spawns 连续刷怪。
## raider_def 保留签名兼容；实际按难度编制刷 AOE 兵种。
static func spawn_enemy_army(state: MatchState, _raider_def: EntityDef) -> void:
	if state.survivor_mode or state.battle_goal == MatchState.BattleGoal.SURVIVE:
		return
	if (state.spawned_wave_mask & ARMY_SPAWNED_BIT) != 0:
		return
	state.spawned_wave_mask |= ARMY_SPAWNED_BIT
	var difficulty := state.difficulty
	if state.run_is_final:
		difficulty = maxi(difficulty, 8)
	if state.battle_goal == MatchState.BattleGoal.CLEAR_WAVES:
		_spawn_map_army(state, difficulty, wave_army_count(difficulty))
		return
	var per_outpost := outpost_raider_count(difficulty)
	var spawned_any := false
	for outpost in state.living_of_faction(MatchState.Faction.ENEMY):
		if outpost.def.kind != EntityDef.Kind.OUTPOST:
			continue
		spawned_any = true
		var kinds: Array = build_enemy_kind_list(difficulty, per_outpost)
		for j in kinds.size():
			var col := j % 4
			var row := int(j / 4)
			var offset := Vector2((float(col) - 1.5) * 0.38, -0.45 - float(row) * 0.42)
			var spawn_pos := state.clamp_world_pos(outpost.pos + offset)
			var def := ContentCatalog.def_for_kind(kinds[j] as EntityDef.Kind)
			state.spawn_at_pos(def, MatchState.Faction.ENEMY, spawn_pos)
	if not spawned_any:
		_spawn_map_army(state, difficulty, wave_army_count(difficulty))


static func evaluate_result(state: MatchState) -> String:
	if state.survivor_mode or state.battle_goal == MatchState.BattleGoal.SURVIVE:
		## 无主城：己方机动军队全灭即失败；一局长图无通关胜利。
		if state.count_living_player_army() <= 0:
			return "失败：军队全灭 · 存活 %.0fs · 击杀 %d" % [state.battle_time, state.kill_count]
		return ""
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


## 击杀掉金：敌军机动单位死亡时发奖一次。
static func _collect_survivor_kills(state: MatchState) -> void:
	for entity in state.entities:
		if entity == null or entity.alive:
			continue
		if entity.faction != MatchState.Faction.ENEMY:
			continue
		if entity.def == null or entity.def.is_building:
			continue
		if state.claimed_kill_ids.has(entity.id):
			continue
		state.claimed_kill_ids[entity.id] = true
		state.gold += ContentCatalog.survivor_kill_gold(entity.def.kind)
		state.kill_count += 1


## 连续刷怪：间隔随存活时间缩短；编制随难度演进；场上敌军封顶。
static func _tick_survivor_spawns(state: MatchState, delta: float) -> void:
	state.difficulty = clampi(int(state.battle_time / 18.0), 0, 8)
	var living_enemies := 0
	for entity in state.living_of_faction(MatchState.Faction.ENEMY):
		if entity.def != null and not entity.def.is_building:
			living_enemies += 1
	if living_enemies >= 22:
		return
	var interval := maxf(0.55, 2.15 - state.battle_time * 0.022)
	state.spawn_timer += delta
	while state.spawn_timer >= interval:
		state.spawn_timer -= interval
		var batch := 1 + int(state.battle_time / 50.0)
		batch = clampi(batch, 1, 3)
		batch = mini(batch, 22 - living_enemies)
		if batch <= 0:
			return
		spawn_survivor_batch(state, state.difficulty, batch)
		living_enemies += batch


static func spawn_survivor_batch(state: MatchState, difficulty: int, count: int) -> void:
	var kinds: Array = build_enemy_kind_list(difficulty, count)
	for j in kinds.size():
		var x := 0.55 + float(j % 5) * 0.9 + float((j * 17) % 7) * 0.05
		var y := float(MatchState.ROWS) - 0.45 - float(int(j / 5)) * 0.35
		var spawn_pos := state.clamp_world_pos(Vector2(x, y))
		var def := ContentCatalog.def_for_kind(kinds[j] as EntityDef.Kind)
		state.spawn_at_pos(def, MatchState.Faction.ENEMY, spawn_pos)


static func _spawn_map_army(state: MatchState, difficulty: int, count: int) -> void:
	var kinds: Array = build_enemy_kind_list(difficulty, count)
	## 编制更大时加宽列数并收紧行距，避免堆出视野。
	var cols := 6 if kinds.size() > 12 else 5
	var row_gap := 0.38 if kinds.size() > 12 else 0.45
	for j in kinds.size():
		var col := j % cols
		var row := int(j / cols)
		var x := 0.45 + float(col) * ((float(MatchState.COLS) - 0.9) / float(maxi(cols - 1, 1)))
		var y := float(MatchState.ROWS) - 0.50 - float(row) * row_gap
		var spawn_pos := state.clamp_world_pos(Vector2(x, y))
		var def := ContentCatalog.def_for_kind(kinds[j] as EntityDef.Kind)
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
			})
	return hits


static func _projectile_kind(kind: EntityDef.Kind) -> String:
	match kind:
		EntityDef.Kind.ARROW_TOWER, EntityDef.Kind.ARCHER, EntityDef.Kind.CROSSBOWMAN, \
		EntityDef.Kind.KEEP:
			return "arrow"
		EntityDef.Kind.TOWN_HALL:
			return "bolt"
		_:
			return "bolt"


## 幸存者军团整体移速（土豆兄弟式：摇杆控队，单位不各自追敌）。
const SURVIVOR_ARMY_SPEED := 2.45


static func _resolve_moves(state: MatchState, delta: float) -> void:
	var actors := state.living_entities()
	actors.sort_custom(func(a: BoardEntity, b: BoardEntity) -> bool: return a.id < b.id)
	for actor in actors:
		if not actor.alive:
			continue
		if actor.def.is_building or actor.def.move_speed <= 0:
			continue
		if state.survivor_mode and actor.faction == MatchState.Faction.PLAYER:
			_move_survivor_army_unit(state, actor, delta)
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


static func _move_survivor_army_unit(state: MatchState, actor: BoardEntity, delta: float) -> void:
	var stick := state.army_move_dir
	if stick.length_squared() < 0.0001:
		## 松杆停走；仍可由 _resolve_attacks 就近开火。
		return
	var dir := stick.normalized()
	var next := actor.pos + dir * (SURVIVOR_ARMY_SPEED * delta)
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
