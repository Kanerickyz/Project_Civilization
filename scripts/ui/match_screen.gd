extends Control
## 对局流程以 FlipMatch.phase 为准。所有结算只经 _show_settlement 推进一次。

const SCOREBOARD := preload("res://assets/poker/scoreboard.png")
const FLIP_SOUND := preload("res://assets/poker/flip.wav")
const NUMBER_FONT := preload("res://assets/fonts/NotoSans-Regular.ttf")
const STAND_COLOR := Color("#097fa1")
const FORFEIT_COLOR := Color("#bd3b28")

@onready var _table: Control = $Table
@onready var _grid: GridContainer = %CardGrid
@onready var _overlay: ColorRect = %ResultOverlay
@onready var _result: Control = $ResultOverlay/Result
@onready var _throw := ChipThrow.new()
@onready var _flip_sound := AudioStreamPlayer.new()

var _match := FlipMatch.new()
var _slots: Array[CardSlotView] = []
var _busy := true
var _level: Label
var _target: Label
var _score: Label
var _hand: Label
var _hint: Label
var _deck: Label
var _stand: Button
var _forfeit: Button
var _bust: Panel
var _signboard: Panel
var _banner: Label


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
	_score = _score_window(board, 1, "本关得分", UiTheme.MINT)
	_hand = _score_window(board, 2, "本轮点数", UiTheme.CREAM)

	_hint = UiTheme.caption(_table, "", Rect2(0, 623, 393, 31), 16)
	_hint.add_theme_constant_override("outline_size", 3)
	_hint.add_theme_color_override("font_outline_color", Color("#481a17"))
	var pile := UiTheme.panel(_table, Rect2(17, 660, 119, 55), Color("#211d21"), Color("#c77b35"))
	for i in 3:
		var back := UiTheme.picture(pile, CardSlotView.BACK, Rect2(8 + i * 2, 9 - i, 30, 40))
		back.rotation_degrees = -8 + i * 7
	_deck = UiTheme.caption(pile, "", Rect2(43, 3, 71, 48), 13)
	_stand = UiTheme.button(_table, "停牌结算", Rect2(147, 660, 229, 55), STAND_COLOR)
	_forfeit = UiTheme.button(_table, "放弃本轮  ·  0 分", Rect2(147, 660, 229, 55), FORFEIT_COLOR)
	_stand.pressed.connect(_resolve_round)
	_forfeit.pressed.connect(_resolve_round)

	_bust = UiTheme.panel(_table, _grid.get_rect().grow(6), Color("#180b1270"), UiTheme.GOLD)
	_signboard = UiTheme.panel(_bust, Rect2(18, 173, 312, 106), Color("#251921"), UiTheme.GOLD)
	_banner = UiTheme.caption(_signboard, "", Rect2(0, 8, 312, 48), 29, UiTheme.RED)
	UiTheme.caption(_signboard, "投一枚免死金牌，重发本轮", Rect2(0, 60, 312, 32), 18, UiTheme.GOLD)
	_table.add_child(_throw)
	_throw.target = _bust.get_rect()
	_throw.handling_changed.connect(_on_handling)
	_throw.released.connect(func(on_target: bool):
		_hint.text = "免死金牌" if on_target else "未投中，金牌已退回"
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
	_stand.show()
	_stand.disabled = true
	_throw.refresh(_match.chips)
	_level.text = "第 %d 关   ·   第 %d/%d 轮" % [
		_match.level_index + 1, _match.round_index + 1, LevelCatalog.ROUNDS_PER_LEVEL
	]
	_score.text = str(_match.level_score())
	_hand.text = "0"
	_hand.add_theme_color_override("font_color", UiTheme.CREAM)
	_hint.text = "点牌翻开，尽量接近 21 点"
	_deck.text = "牌堆  %02d\n弃牌  %02d" % [_match.deck.remaining(), _match.deck.discarded()]
	for slot in _slots:
		slot.deal()
	await get_tree().create_timer(0.46).timeout
	_enable_play()


func _enable_play() -> void:
	_busy = false
	_stand.disabled = not _match.can_stand()
	for slot in _slots:
		slot.interactive = _match.can_flip(slot.slot_index)


func _on_slot_pressed(index: int) -> void:
	if _busy or not _match.flip(index):
		return
	_busy = true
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
	await get_tree().create_timer(0.28).timeout
	if _match.phase == FlipMatch.Phase.PLAYING:
		_hint.text = "正好 21 点！停牌收分" if total == 21 else "继续翻牌，或停牌收下这 %d 分" % total
		_enable_play()
		return
	var origin := _grid.position.x
	var shake := create_tween()
	for delta in [6, -5, 3, 0]:
		shake.tween_property(_grid, "position:x", origin + delta, 0.045)
	_stand.hide()
	if _match.phase == FlipMatch.Phase.BUST_CHOICE:
		# 留出导致爆牌的那张牌，便于核对本轮点数。
		_signboard.position.y = 323 if index in [3, 4, 5] else 173
		_banner.text = "爆牌！  %d > 21" % total
		_bust.show()
		_hint.text = "将金牌拖入或甩向上方牌桌"
		_forfeit.disabled = false
		_forfeit.show()
		_throw.enabled = true
		_busy = false
	else:
		_show_settlement()


func _on_handling(handling: bool) -> void:
	_forfeit.disabled = handling
	if _match.phase == FlipMatch.Phase.BUST_CHOICE:
		_hint.text = "松手投向金框内" if handling else "将金牌拖入或甩向上方牌桌"
		_signboard.visible = not handling


func _on_landed(index: int) -> void:
	if not _match.rescue_round(index):
		return
	_busy = true
	_throw.enabled = false
	_throw.refresh(_match.chips)
	_forfeit.hide()
	_bust.hide()
	_signboard.show()
	_hint.text = "金牌生效！本轮重新发牌"
	await _collect()
	_deal()


func _resolve_round() -> void:
	if _busy:
		return
	if _match.phase == FlipMatch.Phase.BUST_CHOICE:
		if _forfeit.disabled or not _match.forfeit_round():
			return
	elif not _match.stand():
		return
	_show_settlement()


func _show_settlement() -> void:
	_busy = true
	_throw.enabled = false
	_bust.hide()
	_forfeit.hide()
	_stand.hide()
	for slot in _slots:
		slot.interactive = false
	var points := _match.round_scores[-1]
	_hint.text = "本轮得分  +%d" % points if points else "爆牌！本轮得 0 分"
	_score.text = str(_match.level_score())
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
	var won := _match.level_won
	var cleared := won and LevelCatalog.is_final_level(_match.level_index)
	UiTheme.panel(_result, Rect2(0, 0, 336, 326), Color("#361f20"))
	UiTheme.panel(_result, Rect2(9, 9, 318, 58), Color("#b53c16"))
	var title := "第 %d 关%s" % [_match.level_index + 1, "通过！" if won else "未达标"]
	UiTheme.caption(_result, "三关全通！" if cleared else title, Rect2(9, 9, 318, 58), 27)
	var scores := _match.round_scores
	UiTheme.caption(_result, "%d  +  %d  +  %d" % scores, Rect2(10, 77, 316, 32), 18)
	UiTheme.caption(_result, "得分 %d   /   目标 %d" % [_match.level_score(), _match.target], Rect2(10, 109, 316, 42), 24, UiTheme.GOLD)
	var left := _match.chips.remaining(ChipRack.Effect.REDEAL_ROUND)
	UiTheme.caption(_result, "免死金牌还剩 %d 枚" % left, Rect2(10, 151, 316, 28), 15)
	var primary := UiTheme.button(_result, "下一关" if won else "重试本关", Rect2(23, 194, 290, 52))
	primary.visible = not cleared
	primary.pressed.connect(_continue_run)
	var back := UiTheme.button(_result, "回主菜单", Rect2(23, 224 if cleared else 257, 290, 48), FORFEIT_COLOR)
	back.pressed.connect(_return_to_menu)
	_overlay.show()
	_result.scale = Vector2(0.8, 0.8)
	create_tween().tween_property(_result, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _continue_run() -> void:
	if _match.level_won:
		RunSession.advance_after_win()
	else:
		RunSession.retry_level()
	get_tree().change_scene_to_file(RunSession.MATCH_SCENE)


func _return_to_menu() -> void:
	RunSession.clear_run()
	get_tree().change_scene_to_file(RunSession.MENU_SCENE)
