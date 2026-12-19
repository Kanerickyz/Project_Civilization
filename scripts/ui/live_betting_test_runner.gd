extends SceneTree
## 用真实发牌、翻牌、投掷和结算 tween 检查输入互锁，不跳过动画。

var _failed := false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	# Headless 默认是方形窗口；保持逻辑坐标与竖屏牌桌一致。
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.get_node("RunSession").begin_run(49)
	create_timer(15.0).timeout.connect(func():
		push_error("LiveBettingTest: animation did not complete")
		quit(1)
	)
	change_scene_to_file("res://scenes/main/match.tscn")
	await scene_changed
	var table := current_scene
	var game: FlipMatch = table._match
	var tray: ChipThrow = table._throw
	var common := tray.tray_center(ChipRack.Kind.COMMON)
	_click(common)
	_check(not table._throwing and not tray.enabled and not table._slots[0].interactive, "deal blocks input")
	while table._busy:
		await process_frame
	var stand: Vector2 = table._stand.get_global_rect().get_center()
	var first: Vector2 = table._slots[0].get_global_rect().get_center()
	var second: Vector2 = table._slots[1].get_global_rect().get_center()
	_click(first)
	_click(common)
	_click(second)
	_check(game.flipped_count() == 1 and not table._throwing, "first flip blocks a second action")
	while table._busy:
		await process_frame
	_pointer(common, true)
	_pointer(second, false)
	_check(table._throwing, "throw in flight")
	while table._throwing or table._busy:
		_click(stand)
		_click(second)
		await process_frame
	_check(game.flipped_count() == 1 and game.can_stand(), "throw and placement block flip and stand")
	_check(game.stake_count() == 1 and game.hand_score() == game.hand_total() + 1, "late bet applied once")
	_click(StakeLine.CENTER)
	_pointer(StakeLine.CENTER, true)
	_pointer(common, false)
	_check(game.stake_count() == 1 and game.chips.count(ChipRack.Kind.COMMON) == 9, "no manual withdrawal")
	var expected := game.hand_score()
	_click(stand)
	_click(common)
	_click(second)
	_check(not table._throwing and game.phase == FlipMatch.Phase.SETTLING, "stand freezes play")
	_check(game.round_scores.is_empty(), "no credit before animation")
	while table._busy:
		await process_frame
	_check(game.round_scores == [expected] and game.stake_count() == 0, "bank once without carryover")
	_check(game.chips.count(ChipRack.Kind.COMMON) == 10 and tray.enabled, "automatic refund and next hand")
	change_scene_to_file("res://scenes/main/main_menu.tscn")
	await scene_changed
	if not _failed:
		print("LIVE_BETTING_TEST_OK")
	quit(1 if _failed else 0)


func _click(point: Vector2) -> void:
	_pointer(point, true)
	_pointer(point, false)


func _pointer(point: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.pressed = down
	root.push_input(event, true)


func _check(condition: bool, description: String) -> void:
	if not condition:
		_failed = true
		push_error("LiveBettingTest: " + description)
