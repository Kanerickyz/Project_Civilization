extends SceneTree
## GUI 截图：伐木场每经营回合木材收益 30（+基础木收入可见于 note）。
## 勿标注 MatchController 等依赖 Autoload 的类型，避免 -s 早于 Autoload 编译。


const MEDIA := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media"
const ARTIFACTS := "/opt/cursor/artifacts"
const OUT := MEDIA + "/pc-134-lumber-yield-30.png"
const OUT_COPY := ARTIFACTS + "/pc-134-lumber-yield-30.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var err := change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("pc134 capture: failed to open match (%s)" % err)
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.35).timeout
	var controller = _find_match_controller()
	if controller == null:
		push_error("pc134 capture: MatchController missing")
		quit(1)
		return

	controller.state.food = 120
	controller.state.gold = 200
	controller.state.wood = 100
	controller.state.age = MatchState.Age.DARK
	controller.state.phase = MatchState.Phase.ECONOMY
	controller.state.last_income_note = ""
	controller.state_changed.emit()
	await process_frame

	controller.select_build(EntityDef.Kind.LUMBER_CAMP)
	if not controller.try_place_at(Vector2i(1, 1)):
		push_error("pc134 capture: place lumber camp failed")
		quit(1)
		return
	## 放置后可能已进部署；回到经营并结算收入以展示 +木30。
	controller.state.phase = MatchState.Phase.ECONOMY
	controller.state_changed.emit()
	await process_frame

	var wood_before: int = int(controller.state.wood)
	controller.state.apply_economy_income()
	controller.state.phase = MatchState.Phase.ECONOMY
	controller.state.round_index = 2
	controller.state_changed.emit()
	await process_frame
	await create_timer(0.35).timeout

	var wood_gain: int = int(controller.state.wood) - wood_before
	var expect_wood := MatchState.BASE_WOOD_INCOME + 30
	if wood_gain != expect_wood:
		push_error(
			"pc134 capture: wood income want %d got %d note=%s"
			% [expect_wood, wood_gain, controller.state.last_income_note]
		)
		quit(1)
		return
	var lumber := ContentCatalog.lumber_camp()
	if lumber.wood_income != 30:
		push_error("pc134 capture: lumber wood_income want 30 got %d" % lumber.wood_income)
		quit(1)
		return

	DirAccess.make_dir_recursive_absolute(MEDIA)
	DirAccess.make_dir_recursive_absolute(ARTIFACTS)
	if not _save_shot(OUT):
		quit(1)
		return
	_copy_file(OUT, OUT_COPY)
	print(
		"PC134_LUMBER_OK path=%s wood+%d note=%s lumber_income=%d"
		% [OUT, wood_gain, controller.state.last_income_note, lumber.wood_income]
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
	var img: Image = root.get_viewport().get_texture().get_image()
	if img == null:
		push_error("pc134 capture: null image for %s" % path)
		return false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var save_err := img.save_png(path)
	if save_err != OK:
		push_error("pc134 capture: save failed %s (%s)" % [path, save_err])
		return false
	return true


func _copy_file(src: String, dst: String) -> bool:
	var bytes := FileAccess.get_file_as_bytes(src)
	if bytes.is_empty():
		return false
	var f := FileAccess.open(dst, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(bytes)
	f.close()
	return true
