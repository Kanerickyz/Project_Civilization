extends SceneTree
## 驱动真实场景输入与动画，检查结算、奖励弹层和下一手之间的互锁。

var _failed := false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.get_node("RunSession").begin_run(49)
	create_timer(35.0).timeout.connect(func():
		push_error("RoundChoiceTest: animation did not complete")
		quit(1)
	)
	change_scene_to_file("res://scenes/main/match.tscn")
	await scene_changed
	var table := current_scene
	var game: FlipMatch = table._match
	_click(_center(table._slots[0]))
	_check(game.phase == FlipMatch.Phase.PREVIEWING and game.flipped_order.is_empty()
			and not table._overlay.visible and not table._grid.visible, "first hand shows a non-table preview without input or reward")
	var remaining := game.deck.remaining()
	_click(_center(table._pile))
	_check(table._overlay.visible and is_instance_valid(table._deck_browser), "the existing button opens the browser during the preview")
	while table._busy:
		await process_frame
	var first := _center(table._slots[0])
	var second := _center(table._slots[1])
	_check(game.phase == FlipMatch.Phase.PLAYING and table._overlay.visible, "deal completes automatically beneath the browser")
	_click(first)
	_check(game.flipped_order.is_empty(), "browser still blocks flips after the deal")
	var browser: DeckView = table._deck_browser
	_check(browser._hand_page.visible and browser._hand_tab.button_pressed and not browser._deck_page.visible,
			"browser defaults to the current-hand tab")
	_click(_center(browser._deck_tab))
	var scroll: ScrollContainer = browser.find_child("FullDeckScroll", true, false)
	_check(browser._deck_page.visible and browser._deck_tab.button_pressed and not browser._hand_page.visible,
			"full deck is available in the second tab")
	_check(_has_label(browser, "共 26 张") and _has_label(browser, "黑桃原牌  ·  13 张")
			and _has_label(browser, "红桃原牌  ·  13 张"), "full deck counts the two original suits accurately")
	_click(_center(scroll), MOUSE_BUTTON_WHEEL_DOWN)
	await process_frame
	_check(scroll.scroll_vertical == 0 and not scroll.get_v_scroll_bar().visible, "all 26 cards fit without phantom scrolling")
	_click(_center(browser.find_child("CloseDeckBrowser", true, false)))
	_check(not table._overlay.visible and game.deck.remaining() == remaining, "close cannot draw again")
	_click(first)
	_click(second)
	_check(game.flipped_order.size() == 1, "can directly flip, animation blocks another flip")
	while table._busy:
		await process_frame
	_click(_center(table._pile))
	await create_timer(0.25).timeout
	browser = table._deck_browser
	var status_labels := 0
	for node in browser._hand_page.get_children():
		if node is Label and node.text == "已翻":
			status_labels += 1
	_check(browser._hand_page.visible and status_labels == 1, "reopen defaults to the current hand with fresh revealed status")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape, true)
	_check(not table._overlay.visible, "escape closes the browse-only modal")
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
		_check(a in game.slot_cards, "selected preview card is in the dealt hand")
	elif game.phase == FlipMatch.Phase.SELECTING_FROM_DECK:
		await create_timer(0.25).timeout
		var card := game.deck.cards[0]
		var before := game.deck.cards.size()
		_click(_center(table._deck_selection.find_child("DeckCard%d" % card.identity(), true, false)))
		_check(game.phase == FlipMatch.Phase.SELECTING_FROM_DECK, "deck selection awaits confirmation")
		_click(_center(table._deck_selection.find_child("ConfirmDeckCard", true, false)))
		_check(((card.enchanted or card.neighbor_enchanted) and game.deck.cards.size() == before) or game.deck.cards.size() == before - 1,
				"deck reward applies to the selected card before dealing")
	_check(game.phase == FlipMatch.Phase.PREVIEWING, "after reward, the new hand must preview before play")
	_click(first)
	_check(game.flipped_order.is_empty(), "rapid click cannot flip during the transition")
	while table._busy:
		await process_frame
	_check(not table._overlay.visible and game.round_index == 1 and game.phase == FlipMatch.Phase.PLAYING
			and table._slots[0].interactive, "next deal is interactive")
	_check(game.flipped_order.is_empty(), "preview does not reveal the dealt cards")
	await _test_neighbor_settlement()
	_test_depleted_roster_view()
	await create_timer(0.2).timeout # 让最后的入账音完整结束再退出测试。
	if not _failed:
		print("ROUND_CHOICE_TEST_OK")
	quit(1 if _failed else 0)


func _test_neighbor_settlement() -> void:
	const NEIGHBOR := RoundRewards.Kind.NEIGHBOR_ENCHANT
	const TARGET := 8 # 种子 98 的下一手，9♠ 在格 5，9♥ 在左侧格 4。
	root.get_node("RunSession").begin_run(98)
	change_scene_to_file("res://scenes/main/match.tscn")
	await scene_changed
	var table := current_scene
	var game: FlipMatch = table._match
	game.deck.card_by_id(0).neighbor_enchanted = true
	while table._busy:
		await process_frame
	_click(_center(table._slots[0]))
	while table._busy:
		await process_frame
	_click(_center(table._stand))
	while not table._next.visible:
		await process_frame
	_click(_center(table._next))
	await create_timer(0.25).timeout
	var option := game.reward_offers().find(NEIGHBOR)
	_check(option >= 0, "neighbor enchant appears in the three-choice UI")
	if option < 0:
		return
	_click(_center(table._picker.find_child("Reward%d" % option, true, false)))
	await create_timer(0.25).timeout
	var picker: DeckView = table._deck_selection
	var forbidden: Button = picker.find_child("DeckCard0", true, false)
	var target: Button = picker.find_child("DeckCard%d" % TARGET, true, false)
	_check(forbidden.disabled and not target.disabled, "deck picker disables only ineligible neighbor targets")
	_click(_center(target))
	_click(_center(picker.find_child("ConfirmDeckCard", true, false)))
	game.rewards.claim(-1, RoundRewards.Kind.PAIR) # 同一手继续验证整轮倍率拍点。
	while table._busy:
		await process_frame
	var slot: CardSlotView = table._slots[5]
	_check(game.slot_cards[5].identity() == TARGET and not slot._neighbor_enchanted.visible,
			"neighbor seal cannot expose the location of a face-down card")
	_click(_center(table._slots[4]))
	while table._busy:
		await process_frame
	_click(_center(slot))
	while table._busy:
		await process_frame
	_check(slot._neighbor_enchanted.visible and game.hand_total() == 18, "flipped card shows its seal without changing risk")
	_click(_center(table._stand))
	var readout: ScoreReadout = table._score_readout
	var audio = table._score_sfx
	var previous_title := readout._title.text
	while game.phase == FlipMatch.Phase.SETTLING and readout._title.text == previous_title:
		await process_frame
	var first_pitch: float = audio.pitch_scale
	_check(audio.stream == audio._card and is_equal_approx(first_pitch, 1.0), "first card uses the base cue")
	while game.phase == FlipMatch.Phase.SETTLING and readout._note.text != "邻位附魔 ×1.2：9 + 1.8 = 10.8":
		await process_frame
	_check(readout._note.text == "邻位附魔 ×1.2：9 + 1.8 = 10.8", "settlement identifies the triggered card and its increment")
	var neighbor_pitch: float = audio.pitch_scale
	_check(audio.stream == audio._card and neighbor_pitch > first_pitch and game.round_scores.size() == 1,
			"neighbor enchant is part of the second card cue, not a separate multiplier cue or bank")
	await create_timer(0.25).timeout
	_check(readout._change.text == "10.8" and readout._result.text == "19.8" and slot._bonus.text == "+10.8",
			"active card, floating score and running subtotal agree")
	while game.phase == FlipMatch.Phase.SETTLING and readout._title.text != "翻开 2 张  ·  张数倍率":
		await process_frame
	var count_pitch: float = audio.pitch_scale
	_check(audio.stream == audio._multiplier and count_pitch > neighbor_pitch and readout._result.text == "39.6"
			and readout._note.text == "邻位附魔  +1.8  ·  已计入牌分", "card-count cue follows the precise neighbor-adjusted subtotal")
	while game.phase == FlipMatch.Phase.SETTLING and readout._title.text != RoundRewards.title(RoundRewards.Kind.PAIR):
		await process_frame
	_check(audio.stream == audio._multiplier and audio.pitch_scale > count_pitch and readout._result.text == "47.52"
			and game.round_scores.size() == 1, "whole-hand reward plays the next higher cue with no premature credit")
	while not table._next.visible:
		await process_frame
	_check(game.round_scores[-1] == 47 and table._details.text == "小计 47.52，去尾取整" and audio.stream == audio._credit,
			"receipt displays final truncation and plays a distinct closing cue only when credited")


func _test_depleted_roster_view() -> void:
	var game := FlipMatch.new(42)
	for card in game.deck.cards.duplicate():
		if card not in game.slot_cards:
			game.deck.tear(card)
	var snapshot := game.deck_snapshot()
	var spades := snapshot.filter(func(entry: FlipMatch.DeckEntry) -> bool: return entry.card.identity() < 13).size()
	var hearts := snapshot.size() - spades
	var view := DeckView.new()
	root.add_child(view)
	view.open_selection(snapshot, RoundRewards.Kind.NEIGHBOR_ENCHANT)
	_check(_has_label(view, "邻位附魔  ·  9 张") and _has_label(view, "黑桃原牌  ·  %d 张" % spades)
			and _has_label(view, "红桃原牌  ·  %d 张" % hearts), "deck selector counts only the surviving original identities")
	for id in 26:
		var pick: Button = view.find_child("DeckCard%d" % id, true, false)
		_check((pick != null) == (game.deck.card_by_id(id) != null), "deck selection renders only surviving cards")
	view.queue_free()


func _has_label(control: Control, text: String) -> bool:
	for label: Label in control.find_children("*", "Label", true, false):
		if label.text == text:
			return true
	return false


func _center(control: Control) -> Vector2:
	return control.get_global_rect().get_center()


func _click(point: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.position = point
		event.pressed = pressed
		root.push_input(event, true)


func _check(condition: bool, description: String) -> void:
	if not condition:
		_failed = true
		push_error("RoundChoiceTest: " + description)
