extends SceneTree
## GUI 截图：个位经济（开局食10/金8/木12；农田+2；矛兵食3）。
## 勿标注 MatchController 等依赖 Autoload 的类型，避免 -s 早于 Autoload 编译。


const MEDIA := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media"
const ARTIFACTS := "/opt/cursor/artifacts"
const OUT := MEDIA + "/pc-154-clash-scale-economy.png"
const OUT_COPY := ARTIFACTS + "/pc-154-clash-scale-economy.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var err := change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc154 capture: failed to open match (%s)" % err)
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.35).timeout
	var controller = _find_match_controller()
	if controller == null:
		push_error("pc154 capture: MatchController missing")
		quit(1)
		return

	if (
		int(controller.state.food) != RunState.START_FOOD
		or int(controller.state.gold) != RunState.START_GOLD
		or int(controller.state.wood) != RunState.START_WOOD
	):
		push_error(
			"pc154 capture: start resources want %d/%d/%d got %d/%d/%d"
			% [
				RunState.START_FOOD,
				RunState.START_GOLD,
				RunState.START_WOOD,
				controller.state.food,
				controller.state.gold,
				controller.state.wood,
			]
		)
		quit(1)
		return

	var spear := ContentCatalog.spearman()
	var farm := ContentCatalog.farm()
	var lumber := ContentCatalog.lumber_camp()
	if spear.food_cost != 3 or farm.food_income != 2 or lumber.wood_income != 4:
		push_error(
			"pc154 capture: clash scale want spear3/farm2/lumber4 got %d/%d/%d"
			% [spear.food_cost, farm.food_income, lumber.wood_income]
		)
		quit(1)
		return

	## 放置农田 + 兵营，展示个位造价与 HUD 资源。
	controller.state.phase = MatchState.Phase.ECONOMY
	controller.select_build(EntityDef.Kind.FARM)
	if not controller.try_place_at(Vector2i(0, 1)):
		push_error("pc154 capture: place farm failed")
		quit(1)
		return
	controller.select_build(EntityDef.Kind.BARRACKS)
	if not controller.try_place_at(Vector2i(1, 1)):
		push_error("pc154 capture: place barracks failed")
		quit(1)
		return
	controller.state.phase = MatchState.Phase.ECONOMY
	controller.state.last_income_note = "Clash 经济 · 矛兵食%d · 田+食%d · 木场+木%d" % [
		spear.food_cost,
		farm.food_income,
		lumber.wood_income,
	]
	controller.state_changed.emit()
	await process_frame
	await create_timer(0.4).timeout

	DirAccess.make_dir_recursive_absolute(MEDIA)
	DirAccess.make_dir_recursive_absolute(ARTIFACTS)
	if not _save_shot(OUT):
		quit(1)
		return
	_copy_file(OUT, OUT_COPY)
	print(
		"PC154_CLASH_OK path=%s food=%d gold=%d wood=%d spear=%d farm=%d lumber=%d"
		% [
			OUT,
			controller.state.food,
			controller.state.gold,
			controller.state.wood,
			spear.food_cost,
			farm.food_income,
			lumber.wood_income,
		]
	)
	quit(0)


func _find_match_controller():
	var stack: Array = [root]
	while not stack.is_empty():
		var n = stack.pop_back()
		if n == null:
			continue
		if str(n.get_class()) == "Node" or n is Node:
			if n.get_script() != null:
				var path := str(n.get_script().resource_path)
				if path.ends_with("match_controller.gd"):
					return n
		for c in n.get_children():
			stack.append(c)
	return null


func _save_shot(path: String) -> bool:
	var img := root.get_viewport().get_texture().get_image()
	if img == null:
		push_error("pc154 capture: no image for %s" % path)
		return false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var save_err := img.save_png(path)
	if save_err != OK:
		push_error("pc154 capture: save failed %s for %s" % [save_err, path])
		return false
	return true


func _copy_file(src: String, dst: String) -> void:
	var bytes := FileAccess.get_file_as_bytes(src)
	if bytes.is_empty():
		return
	var f := FileAccess.open(dst, FileAccess.WRITE)
	if f != null:
		f.store_buffer(bytes)
		f.close()
