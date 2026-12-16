extends SceneTree
## GUI 截图：PC-139 可持续招兵 + 靶场升级弩手 + 村民跨节点累加。
## 注意：本脚本勿标注 MatchController 等类型，避免 -s 启动时早于 Autoload 编译。


const OUT := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media/pc-139-continuous-recruit.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var err := change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc139 capture: failed to open match (%s)" % err)
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.35).timeout
	var match_screen := current_scene
	if match_screen == null:
		push_error("pc139 capture: no match scene")
		quit(1)
		return
	var controller = match_screen.get_node_or_null("MatchController")
	if controller == null:
		push_error("pc139 capture: no MatchController")
		quit(1)
		return
	## 模拟上一节点快照：闲置 2 + 农田在岗 2，进节点应保留并再 +1。
	var prior_army := [
		{
			"kind": int(EntityDef.Kind.TOWN_HALL),
			"cell_x": 2,
			"cell_y": 0,
			"hp": 40,
			"roster": [],
			"unlocked_kinds": [],
			"assigned_villagers": 0,
		},
		{
			"kind": int(EntityDef.Kind.FARM),
			"cell_x": 1,
			"cell_y": 0,
			"hp": 12,
			"roster": [],
			"unlocked_kinds": [],
			"assigned_villagers": 2,
		},
		{"meta": "villagers", "idle_villagers": 2},
	]
	controller.start_from_run_config({
		"food": 500,
		"gold": 400,
		"wood": 400,
		"age": MatchState.Age.FEUDAL,
		"goal": MatchState.BattleGoal.OUTPOSTS,
		"outpost_count": 1,
		"title": "PC139",
		"difficulty": 1,
		"army_snapshot": prior_army,
	})
	await process_frame
	## 抬高人口上限，便于连招超过旧席位 3。
	for i in 4:
		controller.state.spawn(
			ContentCatalog.house(), MatchState.Faction.PLAYER, Vector2i(4, i)
		)
	## 重新按建筑人口 + 村民核算（房屋加人口上限，不占人口）。
	controller.state.population = 0
	for entity in controller.state.living_of_faction(MatchState.Faction.PLAYER):
		if entity.def.kind == EntityDef.Kind.TOWN_HALL:
			continue
		if MatchState.claims_cell(entity.def):
			controller.state.population += entity.def.population_cost
	controller.state.population += controller.state.villager_total()
	controller.state_changed.emit()
	await process_frame
	if int(controller.state.idle_villagers) != 3:
		push_error(
			"pc139 capture: node-enter idle want 2+1=3 got %d" % controller.state.idle_villagers
		)
		quit(1)
		return
	var farm = controller.state.entity_at(Vector2i(1, 0))
	if farm == null or int(farm.assigned_villagers) != 2:
		push_error("pc139 capture: farm assigned villagers not persisted")
		quit(1)
		return
	controller.select_build(EntityDef.Kind.ARCHERY_RANGE)
	if not controller.try_place_at(Vector2i(0, 1)):
		push_error("pc139 capture: place archery failed")
		quit(1)
		return
	if not controller.select_building_at(Vector2i(0, 1)):
		push_error("pc139 capture: select archery failed")
		quit(1)
		return
	var food_before: int = controller.state.food
	var gold_before: int = controller.state.gold
	## 连招 4 弓（超过旧席位 3）证明可持续；基础只耗食。
	## 截图脚本跳过产兵冷却，专注验证可持续招兵与花费。
	for i in 4:
		var range_b = controller.state.entity_at(Vector2i(0, 1))
		if range_b != null:
			range_b.produce_cooldown = 0.0
		if not controller.try_recruit_unit(EntityDef.Kind.ARCHER):
			push_error("pc139 capture: recruit archer %d failed" % (i + 1))
			quit(1)
			return
	var archer_cost := ContentCatalog.archer().food_cost
	if int(controller.state.food) != food_before - archer_cost * 4:
		push_error("pc139 capture: archer food spend mismatch")
		quit(1)
		return
	if int(controller.state.gold) != gold_before:
		push_error("pc139 capture: basic recruit must not spend gold")
		quit(1)
		return
	if not controller.try_upgrade_selected_building():
		push_error("pc139 capture: upgrade crossbow failed")
		quit(1)
		return
	food_before = controller.state.food
	gold_before = controller.state.gold
	var range_cd = controller.state.entity_at(Vector2i(0, 1))
	if range_cd != null:
		range_cd.produce_cooldown = 0.0
	if not controller.try_recruit_unit(EntityDef.Kind.CROSSBOWMAN):
		push_error("pc139 capture: recruit crossbow failed")
		quit(1)
		return
	var cb := ContentCatalog.crossbowman()
	if int(controller.state.food) != food_before - cb.food_cost:
		push_error("pc139 capture: crossbow food spend mismatch")
		quit(1)
		return
	if int(controller.state.gold) != gold_before - cb.gold_cost:
		push_error("pc139 capture: crossbow gold spend mismatch")
		quit(1)
		return
	controller.state_changed.emit()
	await process_frame
	await create_timer(0.45).timeout
	if not _save_shot(OUT):
		quit(1)
		return
	var archers: int = controller.state.count_kind(
		EntityDef.Kind.ARCHER, MatchState.Faction.PLAYER, true
	)
	var crossbows: int = controller.state.count_kind(
		EntityDef.Kind.CROSSBOWMAN, MatchState.Faction.PLAYER, true
	)
	var archery = controller.state.entity_at(Vector2i(0, 1))
	if archers != 4 or crossbows != 1:
		push_error("pc139 capture: want 4 archers+1 crossbow got %d/%d" % [archers, crossbows])
		quit(1)
		return
	if archery == null or archery.roster.size() != 5:
		push_error(
			"pc139 capture: roster want 5 got %d"
			% (0 if archery == null else archery.roster.size())
		)
		quit(1)
		return
	print(
		"PC139_OK out=%s roster=%d archers=%d crossbow=%d idle=%d farm_v=%d food=%d gold=%d"
		% [
			OUT,
			archery.roster.size(),
			archers,
			crossbows,
			controller.state.idle_villagers,
			farm.assigned_villagers,
			controller.state.food,
			controller.state.gold,
		]
	)
	quit(0)


func _save_shot(path: String) -> bool:
	var img := root.get_viewport().get_texture().get_image()
	if img == null:
		push_error("pc139 capture: no image for %s" % path)
		return false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var save_err := img.save_png(path)
	if save_err != OK:
		push_error("pc139 capture: save failed %s for %s" % [save_err, path])
		return false
	return true
