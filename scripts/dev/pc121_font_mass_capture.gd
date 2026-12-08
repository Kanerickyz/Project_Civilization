extends SceneTree
## GUI 截图：中文字体可读 + 开战有限大军对冲。
## 注意：本脚本勿标注 MatchController 等类型，避免 -s 启动时早于 Autoload 编译。


const FONT_OUT := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media/pc-121-chinese-font-ok.png"
const MASS_OUT := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media/pc-121-mass-combat.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var err := change_scene_to_file("res://scenes/main/main_menu.tscn")
	if err != OK:
		push_error("pc121 capture: failed to open menu (%s)" % err)
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.45).timeout
	if not _save_shot(FONT_OUT):
		quit(1)
		return
	print("PC121_FONT_OK %s" % FONT_OUT)

	err = change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc121 capture: failed to open match (%s)" % err)
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.4).timeout
	var match_screen := current_scene
	if match_screen == null:
		push_error("pc121 capture: no match scene")
		quit(1)
		return
	var controller = match_screen.get_node_or_null("MatchController")
	if controller == null:
		push_error("pc121 capture: no MatchController")
		quit(1)
		return
	controller.state.gold = 240
	controller.state.wood = 100
	controller.state.age = MatchState.Age.FEUDAL
	var cells: Array[Vector2i] = [
		Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1),
		Vector2i(0, 2), Vector2i(1, 2), Vector2i(3, 2), Vector2i(4, 2),
		Vector2i(0, 3), Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 3), Vector2i(4, 3),
	]
	controller.select_build(EntityDef.Kind.SPEARMAN)
	for cell in cells:
		controller.try_place_at(cell)
	controller.start_battle()
	# 接战初期：双方大军仍在场，验证有限编制而非持续刷兵。
	await create_timer(1.1).timeout
	if not _save_shot(MASS_OUT):
		quit(1)
		return
	var raider_count: int = int(controller.state.count_living_raiders())
	var enemy_total := 0
	for entity in controller.state.living_of_faction(MatchState.Faction.ENEMY):
		enemy_total += 1
	print(
		"PC121_MASS_OK %s raiders=%d enemies=%d pop=%d army_spawned=%s"
		% [MASS_OUT, raider_count, enemy_total, controller.state.population, controller.state.enemy_army_spawned()]
	)
	quit(0)


func _save_shot(path: String) -> bool:
	var img := root.get_viewport().get_texture().get_image()
	if img == null:
		push_error("pc121 capture: no image for %s" % path)
		return false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var save_err := img.save_png(path)
	if save_err != OK:
		push_error("pc121 capture: save failed %s for %s" % [save_err, path])
		return false
	return true
