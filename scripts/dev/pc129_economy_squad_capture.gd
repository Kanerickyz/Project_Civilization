extends SceneTree
## GUI 截图：PC-129 回合收入入账 + 军事建筑新回合重建小队。
## 注意：本脚本勿标注 MatchController 等类型，避免 -s 启动时早于 Autoload 编译。


const OUT_BEFORE := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media/pc-129-before.png"
const OUT_AFTER := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media/pc-129-after.png"
const OUT_SQUAD := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media/pc-129-squad-reset.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var err := change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc129 capture: failed to open match (%s)" % err)
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.35).timeout
	var match_screen := current_scene
	if match_screen == null:
		push_error("pc129 capture: no match scene")
		quit(1)
		return
	var controller = match_screen.get_node_or_null("MatchController")
	if controller == null:
		push_error("pc129 capture: no MatchController")
		quit(1)
		return
	controller.state.gold = 400
	controller.state.wood = 200
	controller.state.age = MatchState.Age.DARK
	controller.state.round_index = 1
	controller.state.last_income_note = ""
	controller.state.phase = MatchState.Phase.ECONOMY
	controller.state_changed.emit()
	await process_frame
	var placements: Array = [
		[EntityDef.Kind.FARM, Vector2i(0, 0)],
		[EntityDef.Kind.LUMBER_CAMP, Vector2i(1, 0)],
		[EntityDef.Kind.MILL, Vector2i(3, 0)],
		[EntityDef.Kind.GOLD_MINE, Vector2i(1, 1)],
		[EntityDef.Kind.BARRACKS, Vector2i(0, 1)],
	]
	for item in placements:
		controller.select_build(item[0])
		if not controller.try_place_at(item[1]):
			push_error("pc129 capture: place failed kind=%s cell=%s" % [item[0], item[1]])
			quit(1)
			return
	## 杀光己方机动单位，模拟战后无人。
	for entity in controller.state.entities:
		if entity.faction == MatchState.Faction.PLAYER and not MatchState.claims_cell(entity.def):
			entity.hp = 0
			entity.alive = false
	controller.state.phase = MatchState.Phase.RESULT
	controller.state.result_text = "本回合结束：据点仍在，进入经营"
	controller.state_changed.emit()
	await process_frame
	await create_timer(0.25).timeout
	var gold_before: int = controller.state.gold
	var wood_before: int = controller.state.wood
	var spears_before: int = controller.state.count_kind(
		EntityDef.Kind.SPEARMAN, MatchState.Faction.PLAYER, true
	)
	if spears_before != 0:
		push_error("pc129 capture: expected 0 living spears before continue, got %d" % spears_before)
		quit(1)
		return
	if not _save_shot(OUT_BEFORE):
		quit(1)
		return
	controller.continue_after_battle()
	controller.state_changed.emit()
	await process_frame
	await create_timer(0.35).timeout
	if not _save_shot(OUT_AFTER):
		quit(1)
		return
	## 再截一张强调兵营旁重建小队。
	await create_timer(0.15).timeout
	if not _save_shot(OUT_SQUAD):
		quit(1)
		return
	var gold_gain: int = int(controller.state.gold) - gold_before
	var wood_gain: int = int(controller.state.wood) - wood_before
	var spears_after: int = controller.state.count_kind(
		EntityDef.Kind.SPEARMAN, MatchState.Faction.PLAYER, true
	)
	var expect_gold := MatchState.BASE_GOLD_INCOME + 5 + 8 + 12
	var expect_wood := MatchState.BASE_WOOD_INCOME + 10 + 5
	if gold_gain != expect_gold or wood_gain != expect_wood:
		push_error(
			"pc129 capture: income mismatch gold %d!=%d wood %d!=%d"
			% [gold_gain, expect_gold, wood_gain, expect_wood]
		)
		quit(1)
		return
	if spears_after != 3:
		push_error("pc129 capture: squad reset want 3 spears got %d" % spears_after)
		quit(1)
		return
	print(
		"PC129_OK before=%s after=%s squad=%s gold+%d wood+%d spears=%d note=%s"
		% [
			OUT_BEFORE,
			OUT_AFTER,
			OUT_SQUAD,
			gold_gain,
			wood_gain,
			spears_after,
			controller.state.last_income_note,
		]
	)
	quit(0)


func _save_shot(path: String) -> bool:
	var img := root.get_viewport().get_texture().get_image()
	if img == null:
		push_error("pc129 capture: no image for %s" % path)
		return false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var save_err := img.save_png(path)
	if save_err != OK:
		push_error("pc129 capture: save failed %s for %s" % [save_err, path])
		return false
	return true
