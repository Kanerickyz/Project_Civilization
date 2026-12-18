extends Control
## 对局流程以 FlipMatch.phase 为准。所有结算只经 _show_settlement 推进一次。

const SCOREBOARD := preload("res://assets/poker/scoreboard.png")
const FLIP_SOUND := preload("res://assets/poker/flip.wav")
const NUMBER_FONT := preload("res://assets/fonts/NotoSans-Regular.ttf")

@onready var _table: Control = $Table
@onready var _grid: GridContainer = %CardGrid
@onready var _overlay: ColorRect = %ResultOverlay
@onready var _result: Control = $ResultOverlay/Result
@onready var _throw := ChipThrow.new()
@onready var _line := StakeLine.new()
@onready var _flip_sound := AudioStreamPlayer.new()

var _match := FlipMatch.new()
var _slots: Array[CardSlotView] = []
var _busy := true
var _level: Label
var _target: Label
var _score: Label
var _hand: Label
var _hint: Label
var _pile: Panel
var _deck: Label
var _stand: Button
var _forfeit: Button
var _bust: Panel
var _signboard: Panel
var _banner: Label
var _throwing := false


func _ready() -> void:
	if not RunSession.has_active_run():
		RunSession.begin_run()
	var seed_value := RunSession.run_seed ^ (RunSession.level_index * 9973)
	_match.start_level(RunSession.level_index, seed_value, RunSession.chips)
	_build_table()
	_deal()


func _build_table() -> void:
	for i in LevelCatalog.GRID_SIZE:
		var slot := CardSlotView.new()
		slot.slot_index = i
		slot.pressed_slot.connect(_on_slot_pressed)
		_grid.add_child(slot)
		_slots.append(slot)
	_flip_sound.stream = FLIP_SOUND
	_flip_sound.volume_db = -3
	add_child(_flip_sound)

	var board := UiTheme.picture(_table, SCOREBOARD, Rect2(16, 18, 361, 145))
	_level = UiTheme.caption(board, "", Rect2(80, 5, 201, 36), 19)
	_target = _score_window(board, 0, "过关目标", UiTheme.GOLD)
	_target.text = str(_match.target)
	_score = _score_window(board, 1, "本关得分", UiTheme.SCORE_BLUE)
	_hand = _score_window(board, 2, "本轮点数", UiTheme.CREAM)

	_hint = UiTheme.caption(_table, "", Rect2(0, 623, 393, 31), 16)
	_hint.add_theme_constant_override("outline_size", 3)
	_hint.add_theme_color_override("font_outline_color", Color("#481a17"))
	_pile = UiTheme.panel(_table, Rect2(17, 660, 119, 55), Color("#211d21"), Color("#c77b35"))
	for i in 3:
		var back := UiTheme.picture(_pile, CardSlotView.BACK, Rect2(8 + i * 2, 9 - i, 30, 40))
		back.rotation_degrees = -8 + i * 7
	_deck = UiTheme.caption(_pile, "", Rect2(43, 3, 71, 48), 13)
	_stand = UiTheme.button(_table, "停牌结算", Rect2(147, 660, 229, 55))
	_forfeit = UiTheme.button(_table, "放弃本轮  ·  0 分", Rect2(147, 660, 229, 55), UiTheme.ACTION_RED)
	_stand.pressed.connect(_resolve_round)
	_forfeit.pressed.connect(_resolve_round)

	_bust = UiTheme.panel(_table, _grid.get_rect().grow(6), Color("#180b1270"), UiTheme.GOLD)
	_signboard = UiTheme.panel(_bust, Rect2(18, 173, 312, 106), Color("#251921"), UiTheme.GOLD)
	_banner = UiTheme.caption(_signboard, "", Rect2(0, 8, 312, 48), 29, UiTheme.RED)
	UiTheme.caption(_signboard, "再投 1 枚通用筹码，重发本轮", Rect2(0, 60, 312, 32), 17, UiTheme.GOLD)
	_grid.pivot_offset.x = _grid.size.x / 2
	_table.add_child(_line)
	_line.chip_popped.connect(_highlight_cards)
	_table.add_child(_throw)
	_throw.target = _bust.get_rect()
	_throw.handling_changed.connect(_on_handling)
	_throw.released.connect(func(on_target: bool):
		_hint.text = "筹码落桌中…" if on_target else "未投中，筹码退回"
	)
	_throw.landed.connect(_on_landed)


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
	_throw.enabled = false
	_forfeit.hide()
	_bust.hide()
	_grid.scale = Vector2.ONE
	_hint.position.y = 623
	_stand.show()
	_stand.disabled = true
	_throw.refresh(_match)
	_level.text = "第 %d 关   ·   第 %d/%d 轮" % [
		_match.level_index + 1, _match.round_index + 1, LevelCatalog.ROUNDS_PER_LEVEL
	]
	_score.text = str(_match.level_score())
	_hand.text = "0"
	_hand.add_theme_color_override("font_color", UiTheme.CREAM)
	_stand.text = "停牌结算"
	_hint.text = _stake_text()
	_deck.text = "牌堆  %02d\n弃牌  %02d" % [_match.deck.remaining(), _match.deck.discarded()]
	for slot in _slots:
		slot.deal()
	await get_tree().create_timer(0.46).timeout
	_enable_play()


func _enable_play() -> void:
	_busy = false
	_throw.enabled = _match.flipped_count() == 0
	_stand.disabled = not _match.can_stand()
	for slot in _slots:
		slot.interactive = _match.can_flip(slot.slot_index)


func _stake_text() -> String:
	var bets: Array[String] = []
	var common := _match.stakes.count(ChipRack.Kind.COMMON)
	for kind in ChipRack.SUIT_KINDS:
		var count := _match.stakes.count(kind)
		if count:
			bets.append("%s×%d" % [ChipRack.TITLES[kind], 1 << count])
	if _match.flipped_count() > 0:
		var tally := _match.tally
		var formula := "%d 分 × %d 张" % [tally.face_score, tally.card_count]
		if common:
			formula += " + 通用 %d" % common
		if bets.is_empty():
			return formula + "  ·  超过 21 点爆牌"
		return "  ".join(bets) + "  ·  " + formula
	if common:
		bets.append("通用 +%d" % common)
	if not bets.is_empty():
		return "已押：" + "  ".join(bets)
	for kind in ChipRack.Kind.size():
		if _match.can_stake(kind):
			return "翻牌前可投筹码到牌桌，也可直接翻牌"
	return "暂无筹码，直接翻牌即可"


func _on_slot_pressed(index: int) -> void:
	if _busy or _throwing or not _match.flip(index):
		return
	_busy = true
	_throw.enabled = false
	_stand.disabled = true
	for slot in _slots:
		slot.interactive = false
	_slots[index].play_flip(_match.slot_cards[index])
	_flip_sound.play()
	await get_tree().create_timer(0.18).timeout
	var total := _match.hand_total()
	_hand.text = str(total)
	_hand.add_theme_color_override("font_color", UiTheme.RED if total > 21 else UiTheme.GOLD)
	_pop(_hand)
	if _match.phase == FlipMatch.Phase.PLAYING:
		_hint.text = _stake_text()
		_stand.text = "停牌   +%d 分" % _match.hand_score()
	else:
		_stand.hide()
		_hint.text = "爆牌！" if not _match.lost_count else "爆牌  ·  失去 %d 枚押注" % _match.lost_count
	await get_tree().create_timer(0.28).timeout
	if _match.phase == FlipMatch.Phase.PLAYING:
		_enable_play()
		return
	var origin := _grid.position.x
	var shake := create_tween()
	for delta in [6, -5, 3, 0]:
		shake.tween_property(_grid, "position:x", origin + delta, 0.045)
	if _match.lost_count:
		await _play_chips()
	if _match.phase == FlipMatch.Phase.BUST_CHOICE:
		# 留出导致爆牌的那张牌，便于核对本轮点数。
		_signboard.position.y = 323 if index in [3, 4, 5] else 173
		_banner.text = "爆牌！  %d > 21" % total
		_bust.show()
		_hint.text = _bust_text()
		_forfeit.disabled = false
		_forfeit.show()
		_throw.refresh(_match)
		_throw.enabled = true
		_busy = false
	else:
		_show_settlement()


func _bust_text() -> String:
	var loss := "失去 %d 枚押注  ·  " % _match.lost_count if _match.lost_count else ""
	return loss + "拖通用筹码到金框内救场"


func _on_handling(handling: bool) -> void:
	_throwing = handling
	_forfeit.disabled = handling
	if _busy:
		return
	if _match.phase == FlipMatch.Phase.BUST_CHOICE:
		_hint.text = "松手投向金框内" if handling else _bust_text()
		_signboard.visible = not handling
	elif _match.phase == FlipMatch.Phase.PLAYING:
		_hint.text = "松手投向牌桌  ·  爆牌会失去全部押注" if handling else _stake_text()
		for slot in _slots:
			slot.interactive = not handling and _match.can_flip(slot.slot_index)


func _on_landed(kind: int, center: Vector2, angle: float) -> void:
	if _match.phase == FlipMatch.Phase.PLAYING:
		if _match.stake(kind):
			if _match.stakes.size() == 1:
				# 留出一行摆放筹码，不盖牌面或缩小无押注时的九宫格。
				var fit := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				fit.tween_property(_grid, "scale", Vector2(0.92, 0.92), 0.18)
				_hint.position.y = 628
			_line.place(kind, center, angle)
			_throw.refresh(_match)
		return
	if not _match.rescue_round(kind):
		return
	_busy = true
	_throw.enabled = false
	_throw.refresh(_match)
	_forfeit.hide()
	_bust.hide()
	_signboard.show()
	_hint.text = "救场成功！本轮可重新押注"
	await _collect()
	_deal()


func _resolve_round() -> void:
	if _busy or _throwing:
		return
	if _match.phase == FlipMatch.Phase.BUST_CHOICE:
		if _forfeit.disabled or not _match.forfeit_round():
			return
	else:
		if not _match.can_stand():
			return
		_busy = true
		_stand.disabled = true
		for slot in _slots:
			slot.interactive = false
		var press := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		press.tween_property(_stand, "scale", Vector2.ONE, 0.18).from(Vector2(0.86, 0.86))
		press.parallel().tween_property(_stand, "rotation", 0.0, 0.18).from(-0.055)
		for i in _match.flipped_order:
			_slots[i].pulse()
		await press.finished
		_stand.hide()
		await _play_chips()
		if not _match.stand():
			return
	_show_settlement()


func _play_chips() -> void:
	_pile.hide()
	_hint.text = "爆牌  ·  押注全部作废" if _match.lost_count else "花色加成后的牌面分 × 翻开张数 + 通用分"
	await _line.resolve(_match.tally)
	_pile.show()


func _highlight_cards(step: BlackjackScore.ChipStep) -> void:
	if step.bonus == 0:
		return
	for i in _match.flipped_order:
		if step.kind == ChipRack.SUIT_KINDS[_match.slot_cards[i].suit]:
			_slots[i].pulse()


func _show_settlement() -> void:
	_busy = true
	_throw.enabled = false
	_bust.hide()
	_forfeit.hide()
	_stand.hide()
	for slot in _slots:
		slot.interactive = false
	var points := _match.round_scores[-1]
	_throw.refresh(_match)
	if points:
		_hint.text = "本轮 +%d 分" % points
		if _match.returned_count:
			_hint.text += "  ·  已退还 %d 枚押注" % _match.returned_count
	else:
		_hint.text = "爆牌 0 分"
		if _match.lost_count:
			_hint.text += "  ·  失去 %d 枚押注" % _match.lost_count
	var bank := _match.level_score()
	var count := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	count.tween_method(func(n: int): _score.text = str(n), bank - points, bank, 0.28)
	_pop(_score)
	await get_tree().create_timer(0.8).timeout
	_match.advance_after_round()
	if _match.phase == FlipMatch.Phase.LEVEL_OVER:
		_show_result()
	else:
		await _collect()
		_deal()


func _collect() -> void:
	for slot in _slots:
		slot.collect()
	await get_tree().create_timer(0.19).timeout


func _pop(view: Control) -> void:
	var tween := create_tween()
	tween.tween_property(view, "scale", Vector2(1.22, 1.22), 0.09)
	tween.tween_property(view, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _show_result() -> void:
	_throw.hide()
	var won := _match.level_won
	var cleared := won and LevelCatalog.is_final_level(_match.level_index)
	UiTheme.panel(_result, Rect2(0, 0, 336, 326), Color("#361f20"))
	UiTheme.panel(_result, Rect2(9, 9, 318, 58), Color("#b53c16"))
	var title := "第 %d 关%s" % [_match.level_index + 1, "通过！" if won else "未达标"]
	UiTheme.caption(_result, "三关全通！" if cleared else title, Rect2(9, 9, 318, 58), 27)
	var scores := _match.round_scores
	UiTheme.caption(_result, "%d  +  %d  +  %d" % scores, Rect2(10, 77, 316, 32), 18)
	UiTheme.caption(_result, "得分 %d   /   目标 %d" % [_match.level_score(), _match.target], Rect2(10, 109, 316, 42), 24, UiTheme.GOLD)
	var left := _match.chips.count(ChipRack.Kind.COMMON)
	var balance := "通用筹码 ×%d  ·  剩余救场 %d 次" % [left, _match.chips.rescues_left]
	if _match.reward > 0:
		balance = "奖励 +%d 通用筹码  ·  现有 %d 枚" % [_match.reward, left]
	UiTheme.caption(_result, balance, Rect2(10, 151, 316, 28), 15)
	var primary := UiTheme.button(_result, "进入筹码商店" if won else "重试本关", Rect2(23, 194, 290, 52))
	primary.visible = not cleared
	primary.pressed.connect(_show_shop if won else _continue_run, CONNECT_ONE_SHOT)
	var back := UiTheme.button(_result, "回主菜单", Rect2(23, 224 if cleared else 257, 290, 48), UiTheme.ACTION_RED)
	back.pressed.connect(_return_to_menu)
	_overlay.show()
	_result.scale = Vector2(0.8, 0.8)
	create_tween().tween_property(_result, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _show_shop() -> void:
	_result.hide()
	var shop := ChipShop.new()
	_overlay.add_child(shop)
	shop.finished.connect(_continue_run, CONNECT_ONE_SHOT)
	shop.open(_match.chips, _match.level_index + 2)


func _continue_run() -> void:
	if _match.level_won:
		if not RunSession.advance_after_win():
			return
	else:
		RunSession.retry_level()
	get_tree().change_scene_to_file(RunSession.MATCH_SCENE)


func _return_to_menu() -> void:
	RunSession.clear_run()
	get_tree().change_scene_to_file(RunSession.MENU_SCENE)
