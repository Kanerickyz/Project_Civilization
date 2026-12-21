extends SceneTree
## 驱动真实场景输入与动画，检查结算、奖励弹层和下一手之间的互锁。

var _failed := false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.get_node("RunSession").begin_run(49)
	create_timer(15.0).timeout.connect(func():
		push_error("RoundChoiceTest: animation did not complete")
		quit(1)
	)
	change_scene_to_file("res://scenes/main/match.tscn")
	await scene_changed
	var table := current_scene
	var game: FlipMatch = table._match
	var first := _center(table._slots[0])
	var second := _center(table._slots[1])
	_click(first)
	_check(game.flipped_order.is_empty() and not table._overlay.visible, "first deal blocks input, no reward")
	while table._busy:
		await process_frame
	_click(first)
	_click(second)
	_check(game.flipped_order.size() == 1, "can directly flip, animation blocks another flip")
	while table._busy:
		await process_frame
	_click(_center(table._stand))
	_click(second)
	_check(game.phase == FlipMatch.Phase.SETTLING and game.flipped_order.size() == 1, "stand freezes input")
	_check(game.round_scores.is_empty(), "does not bank before animation")
	while not table._next.visible:
		await process_frame
	_check(game.round_scores == [game.hand_total()], "base score banked once")
	_click(_center(table._next))
	await create_timer(0.25).timeout
	_check(game.phase == FlipMatch.Phase.CHOOSING_REWARD and table._overlay.visible, "reward after first hand")
	var offers := game.reward_offers()
	var option := 0
	for i in offers.size():
		if RoundRewards.needs_card(offers[i]):
			option = i
			break
	_click(_center(table._picker.find_child("Reward%d" % option, true, false)))
	if game.phase == FlipMatch.Phase.SELECTING_CARD:
		await create_timer(0.25).timeout
		var a: PokerCard = game.preview_cards()[8]
		_click(_center(table._picker.find_child("PreviewCard8", true, false)))
		_check(game.phase == FlipMatch.Phase.SELECTING_CARD, "selection awaits confirmation")
		_click(_center(table._picker._confirm))
		_check(game.slot_cards[8] == a, "same preview card at its table position")
	elif game.phase == FlipMatch.Phase.SELECTING_FROM_DECK:
		await create_timer(0.25).timeout
		var card := game.deck.cards[0]
		var before := game.deck.cards.size()
		_click(_center(table._deck_selection.find_child("DeckCard%d" % card.identity(), true, false)))
		_check(game.phase == FlipMatch.Phase.SELECTING_FROM_DECK, "deck selection awaits confirmation")
		_click(_center(table._deck_selection.find_child("ConfirmDeckCard", true, false)))
		_check((card.enchanted and game.deck.cards.size() == before) or game.deck.cards.size() == before - 1,
				"deck reward applies to the selected card before dealing")
	while table._busy:
		await process_frame
	_check(not table._overlay.visible and game.round_index == 1, "next deal is interactive")
	_check(game.flipped_order.is_empty(), "preview does not reveal the dealt cards")
	if not _failed:
		print("ROUND_CHOICE_TEST_OK")
	quit(1 if _failed else 0)


func _center(control: Control) -> Vector2:
	return control.get_global_rect().get_center()


func _click(point: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.pressed = pressed
		root.push_input(event, true)


func _check(condition: bool, description: String) -> void:
	if not condition:
		_failed = true
		push_error("RoundChoiceTest: " + description)
