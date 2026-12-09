extends SceneTree
## GUI 截图：经济建筑回合末金/木产出（食物→金、石→木 stub）。
## 注意：本脚本勿标注 MatchController 等类型，避免 -s 启动时早于 Autoload 编译。


const OUT_BEFORE := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media/pc-127-economy-before.png"
const OUT_AFTER := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media/pc-127-economy-after.png"
const OUT_ROSTER := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media/pc-127-economy-roster.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var err := change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc127 capture: failed to open match (%s)" % err)
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.35).timeout
	var match_screen := current_scene
	if match_screen == null:
		push_error("pc127 capture: no match scene")
		quit(1)
		return
	var controller = match_screen.get_node_or_null("MatchController")
	if controller == null:
		push_error("pc127 capture: no MatchController")
		quit(1)
		return
	controller.state.gold = 400
	controller.state.wood = 200
	controller.state.age = MatchState.Age.FEUDAL
	controller.state_changed.emit()
	await process_frame
	await create_timer(0.2).timeout
	if not _save_shot(OUT_ROSTER):
		quit(1)
		return
	var placements: Array = [
		[EntityDef.Kind.HOUSE, Vector2i(0, 0)],
		[EntityDef.Kind.FARM, Vector2i(1, 0)],
		[EntityDef.Kind.MILL, Vector2i(3, 0)],
		[EntityDef.Kind.LUMBER_CAMP, Vector2i(0, 1)],
		[EntityDef.Kind.GOLD_MINE, Vector2i(1, 1)],
		[EntityDef.Kind.MARKET, Vector2i(3, 1)],
		[EntityDef.Kind.LANDMARK_CHAMBER, Vector2i(4, 0)],
	]
	for item in placements:
		controller.select_build(item[0])
		controller.try_place_at(item[1])
	## 放完后可能已进部署；回到经营展示收入前状态。
	controller.state.phase = MatchState.Phase.ECONOMY
	controller.state.last_income_note = ""
	controller.state_changed.emit()
	await process_frame
	await create_timer(0.3).timeout
	var gold_before: int = controller.state.gold
	var wood_before: int = controller.state.wood
	if not _save_shot(OUT_BEFORE):
		quit(1)
		return
	controller.state.apply_economy_income()
	controller.state.phase = MatchState.Phase.ECONOMY
	controller.state.round_index = 2
	controller.state_changed.emit()
	await process_frame
	await create_timer(0.3).timeout
	if not _save_shot(OUT_AFTER):
		quit(1)
		return
	var gold_gain: int = int(controller.state.gold) - gold_before
	var wood_gain: int = int(controller.state.wood) - wood_before
	## 建筑：田5+磨8+矿12+市6+商会10=41；伐木10+矿石stub5=15；+基础30/15。
	var expect_gold := MatchState.BASE_GOLD_INCOME + 5 + 8 + 12 + 6 + 10
	var expect_wood := MatchState.BASE_WOOD_INCOME + 10 + 5
	if gold_gain != expect_gold or wood_gain != expect_wood:
		push_error(
			"pc127 capture: income mismatch gold %d!=%d wood %d!=%d"
			% [gold_gain, expect_gold, wood_gain, expect_wood]
		)
		quit(1)
		return
	print(
		"PC127_ECONOMY_OK before=%s after=%s roster=%s gold+%d wood+%d note=%s"
		% [OUT_BEFORE, OUT_AFTER, OUT_ROSTER, gold_gain, wood_gain, controller.state.last_income_note]
	)
	quit(0)


func _save_shot(path: String) -> bool:
	var img := root.get_viewport().get_texture().get_image()
	if img == null:
		push_error("pc127 capture: no image for %s" % path)
		return false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var save_err := img.save_png(path)
	if save_err != OK:
		push_error("pc127 capture: save failed %s for %s" % [save_err, path])
		return false
	return true
