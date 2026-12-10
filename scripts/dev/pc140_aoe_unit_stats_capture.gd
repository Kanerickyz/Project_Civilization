extends SceneTree
## GUI 截图：PC-140 军事单位 AOE4 比例数值同屏。
## 注意：本脚本勿标注 MatchController 等类型，避免 -s 启动时早于 Autoload 编译。


const OUT := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media/pc-140-aoe-unit-stats.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var err := change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc140 capture: failed to open match (%s)" % err)
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.35).timeout
	var match_screen := current_scene
	if match_screen == null:
		push_error("pc140 capture: no match scene")
		quit(1)
		return
	var controller = match_screen.get_node_or_null("MatchController")
	if controller == null:
		push_error("pc140 capture: no MatchController")
		quit(1)
		return
	controller.state.food = 500
	controller.state.gold = 400
	controller.state.wood = 300
	controller.state.age = MatchState.Age.FEUDAL
	## 抬高人口，便于摆满军事单位。
	for i in 5:
		controller.state.spawn(ContentCatalog.house(), MatchState.Faction.PLAYER, Vector2i(4, i))
	controller.state.population = 0
	controller.state_changed.emit()
	await process_frame
	var placements: Array = [
		[EntityDef.Kind.SPEARMAN, Vector2i(0, 1)],
		[EntityDef.Kind.ARCHER, Vector2i(1, 1)],
		[EntityDef.Kind.CROSSBOWMAN, Vector2i(2, 1)],
		[EntityDef.Kind.MAN_AT_ARMS, Vector2i(3, 1)],
		[EntityDef.Kind.HORSEMAN, Vector2i(0, 2)],
		[EntityDef.Kind.BATTERING_RAM, Vector2i(1, 2)],
		[EntityDef.Kind.SPEARMAN, Vector2i(2, 2)],
		[EntityDef.Kind.ARCHER, Vector2i(3, 2)],
		[EntityDef.Kind.ARROW_TOWER, Vector2i(2, 3)],
	]
	for item in placements:
		var def = ContentCatalog.def_for_kind(item[0])
		controller.state.spawn(def, MatchState.Faction.PLAYER, item[1])
	controller.state.spawn(
		ContentCatalog.raider(), MatchState.Faction.ENEMY, Vector2i(1, 6)
	)
	controller.state.spawn(
		ContentCatalog.raider(), MatchState.Faction.ENEMY, Vector2i(3, 6)
	)
	var lines: PackedStringArray = PackedStringArray()
	lines.append("AOE4比例 · 矛%d/%d 弓%d/%d 弩%d/%d" % [
		ContentCatalog.spearman().max_hp, ContentCatalog.spearman().attack,
		ContentCatalog.archer().max_hp, ContentCatalog.archer().attack,
		ContentCatalog.crossbowman().max_hp, ContentCatalog.crossbowman().attack,
	])
	lines.append("甲%d/%d 骑%d/%d 车%d/%d 掠%d/%d" % [
		ContentCatalog.man_at_arms().max_hp, ContentCatalog.man_at_arms().attack,
		ContentCatalog.horseman().max_hp, ContentCatalog.horseman().attack,
		ContentCatalog.battering_ram().max_hp, ContentCatalog.battering_ram().attack,
		ContentCatalog.raider().max_hp, ContentCatalog.raider().attack,
	])
	controller.state_changed.emit()
	await process_frame
	## state_changed 会刷新 HUD，说明文字放在最后写入。
	var hint = match_screen.get_node_or_null("%HintLabel")
	if hint != null:
		hint.text = "\n".join(lines)
	var phase = match_screen.get_node_or_null("%PhaseLabel")
	if phase != null:
		phase.text = "PC-140 · AOE4 单位数值"
	var result = match_screen.get_node_or_null("%ResultLabel")
	if result != null:
		result.visible = true
		result.text = lines[1]
	await process_frame
	await create_timer(0.4).timeout
	if not _save_shot(OUT):
		quit(1)
		return
	print("PC140_AOE_UNIT_STATS_OK %s" % OUT)
	print("PC140_STATS %s | %s" % [lines[0], lines[1]])
	quit(0)


func _save_shot(path: String) -> bool:
	var img := root.get_viewport().get_texture().get_image()
	if img == null:
		push_error("pc140 capture: no image for %s" % path)
		return false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var save_err := img.save_png(path)
	if save_err != OK:
		push_error("pc140 capture: save failed %s for %s" % [save_err, path])
		return false
	return true
