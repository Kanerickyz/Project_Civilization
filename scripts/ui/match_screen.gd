extends Control
## 牌桌显示与动画。手牌推进、奖励和计分都由 FlipMatch 决定。

signal _score_beat_finished

const SCOREBOARD := preload("res://assets/poker/scoreboard.png")
const FLIP_SOUND := preload("res://assets/poker/flip.wav")
const NUMBER_FONT := preload("res://assets/fonts/NotoSans-Regular.ttf")
const HandDealPreview := preload("res://scripts/ui/hand_deal_preview.gd")
const ScoreSfx := preload("res://scripts/ui/score_sfx.gd")
const PERKS_TEXT_WIDTH := 347
const Kind := RoundRewards.Kind
const Phase := FlipMatch.Phase

@onready var _table: Control = $Table
@onready var _grid: GridContainer = %CardGrid
@onready var _overlay: ColorRect = %ResultOverlay
@onready var _result: Control = $ResultOverlay/Result
@onready var _score_readout := ScoreReadout.new()
@onready var _flip_sound := AudioStreamPlayer.new()
@onready var _score_sfx := ScoreSfx.new()

var _match: FlipMatch
var _slots: Array[CardSlotView] = []
var _busy := true
var _leaving_table := false
var _level: Label
var _target: Label
var _score: Label
var _hand: Label
var _limit_badge: Panel
var _hint: Label
var _perks_panel: Panel
var _perks: Label
var _sort_rank: Button
var _sort_suit: Button
var _pile: Button
var _stand: Button
var _receipt: Panel
var _credited: Label
var _details: Label
var _next: Button
var _picker: RewardPicker
var _deck_selection: DeckView
var _deck_browser: DeckView


func _ready() -> void:
	if RunSession.game == null:
		RunSession.begin_run()
	_match = RunSession.game
	_build_table()
	_deal()


func _exit_tree() -> void:
	# 节点卸载会销毁 Tween 而不发 finished；主动结束正在等待的结算。
	_leaving_table = true
	_score_beat_finished.emit()


func _build_table() -> void:
	_grid.columns = LevelCatalog.GRID_COLUMNS
	for i in LevelCatalog.GRID_SIZE:
		var slot := CardSlotView.new()
		slot.slot_index = i
		slot.pressed_slot.connect(_on_slot_pressed)
		_grid.add_child(slot)
		_slots.append(slot)
	_flip_sound.stream = FLIP_SOUND
	_flip_sound.volume_db = -3
	add_child(_flip_sound)
	add_child(_score_sfx)

	var board := UiTheme.picture(_table, SCOREBOARD, Rect2(16, 18, 361, 145))
	_level = UiTheme.caption(board, "", Rect2(77, 5, 207, 36), 18)
	_target = _score_window(board, 0, "过关目标", UiTheme.GOLD)
	_score = _score_window(board, 1, "本关得分", UiTheme.SCORE_BLUE)
	_hand = _score_window(board, 2, "爆牌点数", UiTheme.CREAM)
	_limit_badge = UiTheme.panel(board, Rect2(247, 55, 95, 23), UiTheme.GOLD, UiTheme.CREAM)
	var badge_text := UiTheme.caption(_limit_badge, "已达上限", Rect2(0, 0, 95, 23), 15, UiTheme.INK)
	badge_text.add_theme_constant_override("shadow_offset_y", 0)

	_hint = UiTheme.caption(_table, "", Rect2(12, 619, 369, 38), 17)
	_hint.add_theme_constant_override("outline_size", 4)
	_hint.add_theme_color_override("font_outline_color", UiTheme.INK)
	_perks_panel = UiTheme.panel(_table, Rect2(16, 654, 361, 119), Color("#1b2935f5"), Color("#bc915e"))
	_perks = UiTheme.caption(_perks_panel, "", Rect2(7, 2, PERKS_TEXT_WIDTH, 61), 13, UiTheme.CREAM)
	_pile = UiTheme.button(_perks_panel, "查看牌", Rect2(8, 69, 107, 40), Color("#504030"))
	_pile.pressed.connect(_open_deck)
	_sort_rank = UiTheme.button(_perks_panel, "按大小排序", Rect2(122, 69, 111, 40), Color("#215d67"))
	_sort_rank.pressed.connect(_sort.bind(Kind.SORT_RANK))
	_sort_suit = UiTheme.button(_perks_panel, "按花色排序", Rect2(240, 69, 113, 40), Color("#215d67"))
	_sort_suit.pressed.connect(_sort.bind(Kind.SORT_SUIT))
	for control in [_pile, _sort_rank, _sort_suit]:
		control.add_theme_font_size_override("font_size", 16)
	_stand = UiTheme.button(_table, "停牌结算", Rect2(16, 784, 361, 53), Color("#95641a"))
	_stand.pressed.connect(_resolve_round)

	_table.add_child(_score_readout)
	_receipt = UiTheme.panel(_table, Rect2(16, 768, 216, 69))
	_credited = UiTheme.caption(_receipt, "", Rect2(3, 1, 210, 35), 20, UiTheme.GOLD)
	_details = UiTheme.caption(_receipt, "", Rect2(3, 36, 210, 26), 13)
	_next = UiTheme.button(_table, "", Rect2(239, 768, 138, 69), Color("#95641a"))
	_next.add_theme_font_size_override("font_size", 18)
	_next.pressed.connect(_advance)


func _score_window(board: Control, index: int, title: String, color: Color) -> Label:
	var x := 12 + 114 * index
	UiTheme.caption(board, title, Rect2(x, 55, 109, 24), 14)
	var number := UiTheme.caption(board, "", Rect2(x, 73, 109, 50), 36, color)
	var font := FontVariation.new()
	font.base_font = NUMBER_FONT
	font.variation_embolden = 1.0
	font.spacing_glyph = 2
	number.add_theme_font_override("font", font)
	return number


func _deal() -> void:
	_busy = true
	_score_readout.hide()
	_receipt.hide()
	_next.hide()
	_hint.show()
	_perks_panel.show()
	_stand.show()
	_level.text = _hand_title(_match.level_index, _match.round_index)
	_target.text = str(_match.target)
	_score.text = str(_match.level_score())
	_hand.text = "0"
	_hand.add_theme_color_override("font_color", UiTheme.CREAM)
	_update_perks()
	_refresh_play()
	if _match.phase == Phase.PREVIEWING:
		_grid.hide()
		var preview := HandDealPreview.new()
		preview.name = "HandDealPreview"
		_table.add_child(preview)
		await preview.play(_match.current_hand_snapshot())
		preview.queue_free()
		_hint.text = "正在发牌…"
		_grid.show()
	for slot in _slots:
		var card := _match.slot_cards[slot.slot_index]
		slot.deal(card == _match.marked_card)
	await get_tree().create_timer(0.46).timeout
	_match.begin_play()
	_busy = false
	_refresh_play()


func _update_perks() -> void:
	var unlocked := _match.rewards.unlocked()
	_perks.text = "本趟强化：暂无" if unlocked.is_empty() else _perks_summary(unlocked)
	_sort_rank.visible = _match.rewards.has(Kind.SORT_RANK)
	_sort_suit.visible = _match.rewards.has(Kind.SORT_SUIT)


func _perks_summary(unlocked: Array[RoundRewards.Kind]) -> String:
	var lines := PackedStringArray()
	var line := "本趟强化："
	var font := _perks.get_theme_font("font")
	var font_size := _perks.get_theme_font_size("font_size")
	for i in unlocked.size():
		var title := RoundRewards.title(unlocked[i])
		var joined := line + ("" if i == 0 else "  ·  ") + title
		if font.get_string_size(joined, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= PERKS_TEXT_WIDTH:
			line = joined
		else:
			lines.append(line)
			line = title
	lines.append(line)
	return "\n".join(lines)


func _refresh_play() -> void:
	var locked := _busy or _deck_browser != null
	_stand.disabled = locked or not _match.can_stand()
	_pile.disabled = not _can_browse()
	_sort_rank.disabled = locked
	_sort_suit.disabled = locked
	for slot in _slots:
		slot.interactive = not locked and _match.can_flip(slot.slot_index)
	_limit_badge.visible = _match.at_bust_limit()
	if _match.tally.is_bust():
		_hint.text = "爆牌！  %d > %d" % [_match.hand_total(), _match.bust_limit()]
	elif _match.at_bust_limit():
		_hint.text = "已达 %d 点  ·  可以停牌，也可继续翻" % _match.bust_limit()
	elif _match.phase == Phase.PREVIEWING:
		_hint.text = "看完会自动发牌  ·  随时可再查看"
	elif _match.flipped_order.is_empty():
		_hint.text = "直接点击盖牌  ·  超过 %d 点爆牌" % _match.bust_limit()
	elif _match.tally.points != _match.tally.face_points:
		_hint.text = "爆牌点 %d / %d  ·  计分牌点 %d" % [
			_match.tally.points, _match.bust_limit(), _match.tally.face_points
		]
	else:
		_hint.text = "已翻 %d / %d 张  ·  爆牌线 %d 点" % [
			_match.flipped_order.size(), LevelCatalog.GRID_SIZE, _match.bust_limit()
		]


func _can_browse() -> bool:
	return _deck_browser == null and _perks_panel.visible and (
		_match.phase == Phase.PREVIEWING or (_match.phase == Phase.PLAYING and not _busy)
	)


func _open_deck() -> void:
	if not _can_browse():
		return
	_deck_browser = DeckView.new()
	_deck_browser.name = "DeckBrowser"
	_refresh_play()
	_result.hide()
	_overlay.show()
	_overlay.add_child(_deck_browser)
	_deck_browser.open_browser(_match.current_hand_snapshot(), _match.deck_snapshot())
	_deck_browser.closed.connect(_close_deck)


func _close_deck() -> void:
	_overlay.remove_child(_deck_browser)
	_deck_browser.queue_free()
	_deck_browser = null
	_overlay.hide()
	_refresh_play()
	_pile.grab_focus()


func _sort(kind: RoundRewards.Kind) -> void:
	if _busy or _deck_browser != null:
		return
	var old_order := _match.slot_cards.duplicate()
	if not _match.sort_hand(kind):
		return
	var reordered: Array[CardSlotView] = []
	for card in _match.slot_cards:
		reordered.append(_slots[old_order.find(card)])
	_slots = reordered
	for i in _slots.size():
		_slots[i].slot_index = i
		_grid.move_child(_slots[i], i)
	_refresh_play()
	_hint.text = "%s  ·  已翻 %d 张" % [
		"已按大小排序" if kind == Kind.SORT_RANK else "已按花色排序",
		_match.flipped_order.size()
	]


func _on_slot_pressed(index: int) -> void:
	if _busy or _deck_browser != null or not _match.flip(index):
		return
	_busy = true
	_refresh_play()
	_limit_badge.hide()
	_slots[index].play_flip(_match.slot_cards[index])
	_flip_sound.play()
	await get_tree().create_timer(0.18).timeout
	_hand.text = str(_match.hand_total())
	_hand.add_theme_color_override("font_color", UiTheme.RED if _match.tally.is_bust() else UiTheme.GOLD)
	_limit_badge.visible = _match.at_bust_limit()
	_pop(_hand)
	await get_tree().create_timer(0.31).timeout
	if _match.phase == Phase.PLAYING:
		_busy = false
		_refresh_play()
		return
	var origin := _grid.position.x
	var shake := create_tween()
	for delta in [6, -5, 3, 0]:
		shake.tween_property(_grid, "position:x", origin + delta, 0.045)
	await _score_beat(shake.finished)
	if _leaving_table:
		return
	_hide_actions()
	await _score_beat(_score_readout.begin(_match.tally).finished)
	if not _leaving_table:
		_show_receipt()


func _resolve_round() -> void:
	if _busy or _deck_browser != null or not _match.lock_stand():
		return
	_busy = true
	_refresh_play()
	_hide_actions()
	var tally := _match.tally
	await _score_beat(_score_readout.begin(tally).finished)
	if _leaving_table:
		return
	var sum := 0
	for i in tally.card_count:
		var points := tally.card_points[i]
		var bonus := tally.card_bonuses[i]
		_slots[_match.flipped_order[i]].pop_points(points * 10 + bonus)
		_score_sfx.play_card(i)
		await _score_beat(_score_readout.count_card(i, tally.card_count, sum, points, bonus).finished)
		if _leaving_table:
			return
		sum += points * 10 + bonus
	_score_readout.multiply_cards(tally)
	_score_sfx.play_multiplier(tally.card_count, 0)
	await _score_beat(get_tree().create_timer(0.56).timeout)
	if _leaving_table:
		return
	for i in tally.steps.size():
		for slot in _match.flipped_order:
			_slots[slot].pulse()
		_score_readout.show_multiplier(tally.steps[i])
		_score_sfx.play_multiplier(tally.card_count, i + 1)
		await _score_beat(get_tree().create_timer(0.62).timeout)
		if _leaving_table:
			return
	if _match.stand():
		_score_sfx.play_credit()
		_show_receipt()


func _score_beat(finished: Signal) -> Signal:
	finished.connect(_score_beat_finished.emit, CONNECT_ONE_SHOT)
	return _score_beat_finished


func _hide_actions() -> void:
	_hint.hide()
	_perks_panel.hide()
	_stand.hide()
	_limit_badge.hide()


func _show_receipt() -> void:
	var points := _match.round_scores[-1]
	var bank := _match.level_score()
	var tally := _match.tally
	_credited.text = "本轮入账  +%d" % points if not tally.is_bust() else "爆牌  ·  本轮 0 分"
	_credited.add_theme_color_override("font_color", UiTheme.RED if tally.is_bust() else UiTheme.GOLD)
	_details.text = "本关累计 %d / %d" % [bank, _match.target]
	if tally.score_units % BlackjackScore.SCORE_SCALE != 0:
		_details.text = "小计 %s，去尾取整" % BlackjackScore.display_units(tally.score_units)
	_receipt.show()
	_pop(_credited)
	var count := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	count.tween_method(func(n: int): _score.text = str(n), bank - points, bank, 0.28)
	_pop(_score)
	if _match.has_next_reward():
		_next.text = "选择奖励" if _match.next_level_index() == _match.level_index else "过关 · 选奖励"
	elif _match.has_next_hand():
		_next.text = "下一轮"
	else:
		_next.text = "查看关卡结果"
	_next.show()
	_next.grab_focus()


func _advance() -> void:
	if not _match.advance_after_round():
		return
	_score_sfx.stop()
	_next.hide()
	match _match.phase:
		Phase.CHOOSING_REWARD:
			_show_rewards()
		Phase.PREVIEWING:
			_deal_after_collect()
		Phase.LEVEL_OVER:
			_show_result()


func _show_rewards() -> void:
	_result.hide()
	_overlay.show()
	_picker = RewardPicker.new()
	_overlay.add_child(_picker)
	var context := "本轮已入账 · 下一手发牌前领取"
	if _match.next_level_index() != _match.level_index:
		context = "第 %d 关通过 · 本关得分 %d" % [_match.level_index + 1, _match.level_score()]
	_picker.show_offers(_match.reward_offers(), _next_hand_title(), context)
	_picker.reward_chosen.connect(_on_reward_chosen)


func _on_reward_chosen(kind: RoundRewards.Kind) -> void:
	if not _match.choose_reward(kind):
		return
	_remove_picker()
	if _match.phase == Phase.SELECTING_CARD:
		_picker = RewardPicker.new()
		_overlay.add_child(_picker)
		_picker.show_preview(kind, _match.preview_cards(), _next_hand_title())
		_picker.card_chosen.connect(_on_preview_confirmed)
	elif _match.phase == Phase.SELECTING_FROM_DECK:
		_deck_selection = DeckView.new()
		_overlay.add_child(_deck_selection)
		_deck_selection.open_selection(_match.deck_snapshot(), kind)
		_deck_selection.card_selected.connect(_on_deck_card_chosen)
	else:
		_overlay.hide()
		_deal_after_collect()


func _on_preview_confirmed(slot: int) -> void:
	if not _match.confirm_preview(slot):
		return
	_remove_picker()
	_overlay.hide()
	_deal_after_collect()


func _on_deck_card_chosen(id: int) -> void:
	if not _match.confirm_deck_card(id):
		return
	_deck_selection.queue_free()
	_deck_selection = null
	_overlay.hide()
	_deal_after_collect()


func _remove_picker() -> void:
	_overlay.remove_child(_picker)
	_picker.queue_free()
	_picker = null


func _deal_after_collect() -> void:
	_score_sfx.stop()
	_score_readout.hide()
	_receipt.hide()
	for slot in _slots:
		slot.collect()
	await get_tree().create_timer(0.19).timeout
	_deal()


func _pop(view: Control) -> void:
	var tween := create_tween()
	tween.tween_property(view, "scale", Vector2(1.18, 1.18), 0.09)
	tween.tween_property(view, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _show_result() -> void:
	_result.show()
	_overlay.show()
	var won := _match.level_won
	UiTheme.panel(_result, Rect2(0, 0, 336, 326), Color("#361f20"))
	UiTheme.panel(_result, Rect2(9, 9, 318, 58), Color("#b53c16"))
	var title := "%d 关全通！" % LevelCatalog.level_count() if won else "第 %d 关未达标" % (_match.level_index + 1)
	UiTheme.caption(_result, title, Rect2(9, 9, 318, 58), 27)
	var scores := PackedStringArray()
	for score in _match.round_scores:
		scores.append(str(score))
	UiTheme.caption(_result, "  +  ".join(scores), Rect2(10, 78, 316, 32), 18)
	UiTheme.caption(_result, "得分 %d   /   目标 %d" % [_match.level_score(), _match.target], Rect2(10, 111, 316, 43), 24, UiTheme.GOLD)
	if not won:
		UiTheme.caption(_result, "重试保留强化与牌库变化，奖励不重领", Rect2(8, 157, 320, 27), 15)
		var retry := UiTheme.button(_result, "重试本关", Rect2(23, 194, 290, 52), Color("#95641a"))
		retry.pressed.connect(_retry_level)
	var back := UiTheme.button(_result, "回主菜单", Rect2(23, 224 if won else 257, 290, 48), UiTheme.ACTION_RED)
	back.pressed.connect(_return_to_menu)
	create_tween().tween_property(_result, "scale", Vector2.ONE, 0.25).from(Vector2(0.8, 0.8)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _retry_level() -> void:
	if not _match.retry_level():
		return
	for child in _result.get_children():
		_result.remove_child(child)
		child.queue_free()
	_overlay.hide()
	_deal_after_collect()


func _return_to_menu() -> void:
	_score_sfx.stop()
	RunSession.clear_run()
	get_tree().change_scene_to_file(RunSession.MENU_SCENE)


func _next_hand_title() -> String:
	return "下一手  ·  " + _hand_title(_match.next_level_index(), _match.next_round_index())


static func _hand_title(level: int, round_index: int) -> String:
	return "第 %d/%d 关  ·  第 %d/%d 轮" % [
		level + 1, LevelCatalog.level_count(), round_index + 1, LevelCatalog.ROUNDS_PER_LEVEL
	]
