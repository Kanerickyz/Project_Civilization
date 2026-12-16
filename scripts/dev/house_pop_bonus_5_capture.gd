extends SceneTree
## GUI 截图：房屋人口上限 +5（HUD 人+5 / 人口上限 16→21）。
## 勿标注 MatchController 等依赖 Autoload 的类型，避免 -s 早于 Autoload 编译。


const MEDIA := "/cursor/stores/bc-01a14e65-b45b-721a-8343-8cf4d4fbed1b/media"
const ARTIFACTS := "/opt/cursor/artifacts"
const OUT := MEDIA + "/house-pop-bonus-5.png"
const OUT_COPY := ARTIFACTS + "/house-pop-bonus-5.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var err := change_scene_to_file("res://scenes/main/match.tscn")
	if err != OK:
		push_error("house pop capture: failed to open match (%s)" % err)
		quit(1)
		return
	await process_frame
	await process_frame
	await create_timer(0.35).timeout
	var controller = _find_match_controller()
	if controller == null:
		push_error("house pop capture: MatchController missing")
		quit(1)
		return

	controller.state.food = 120
	controller.state.gold = 200
	controller.state.wood = 100
	controller.state.age = MatchState.Age.DARK
	controller.state.phase = MatchState.Phase.ECONOMY
	controller.state_changed.emit()
	await process_frame

	var house_def := ContentCatalog.house()
	if house_def.population_bonus != 5:
		push_error(
			"house pop capture: population_bonus want 5 got %d" % house_def.population_bonus
		)
		quit(1)
		return

	var cap_before: int = int(controller.state.population_cap())
	controller.select_build(EntityDef.Kind.HOUSE)
	if not controller.try_place_at(Vector2i(1, 1)):
		push_error("house pop capture: place house failed")
		quit(1)
		return
	controller.state.phase = MatchState.Phase.ECONOMY
	controller.state_changed.emit()
	await process_frame
	await create_timer(0.35).timeout

	var cap_after: int = int(controller.state.population_cap())
	if cap_after != cap_before + 5:
		push_error(
			"house pop capture: cap want %d got %d (before=%d)"
			% [cap_before + 5, cap_after, cap_before]
		)
		quit(1)
		return

	DirAccess.make_dir_recursive_absolute(MEDIA)
	DirAccess.make_dir_recursive_absolute(ARTIFACTS)
	if not _save_shot(OUT):
		quit(1)
		return
	_copy_file(OUT, OUT_COPY)
	print(
		"HOUSE_POP_BONUS_5_OK %s cap=%d→%d bonus=%d version=%s"
		% [OUT, cap_before, cap_after, house_def.population_bonus, ProjectSettings.get_setting("application/config/version")]
	)
	quit(0)


func _find_match_controller():
	var scene := current_scene
	if scene == null:
		return null
	var direct = scene.get_node_or_null("MatchController")
	if direct != null:
		return direct
	return scene.find_child("MatchController", true, false)


func _save_shot(path: String) -> bool:
	var img := root.get_viewport().get_texture().get_image()
	if img == null:
		push_error("house pop capture: no image for %s" % path)
		return false
	var save_err := img.save_png(path)
	if save_err != OK:
		push_error("house pop capture: save failed %s for %s" % [save_err, path])
		return false
	return true


func _copy_file(src: String, dst: String) -> void:
	var bytes := FileAccess.get_file_as_bytes(src)
	if bytes.is_empty():
		return
	var f := FileAccess.open(dst, FileAccess.WRITE)
	if f == null:
		return
	f.store_buffer(bytes)
	f.close()
