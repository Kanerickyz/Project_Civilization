extends Control
## 翻牌闯关主舞台：顶栏目标/得分，中部 3×3，底栏停牌与牌堆信息。


@onready var _background: ColorRect = $Background
@onready var _level_label: Label = %LevelLabel
@onready var _target_label: Label = %TargetLabel
@onready var _score_label: Label = %ScoreLabel
@onready var _round_label: Label = %RoundLabel
@onready var _hand_label: Label = %HandLabel
@onready var _hint_label: Label = %HintLabel
@onready var _deck_label: Label = %DeckLabel
@onready var _stand_button: Button = %StandButton
@onready var _card_grid: GridContainer = %CardGrid
@onready var _overlay: ColorRect = %ResultOverlay
@onready var _overlay_title: Label = %OverlayTitle
@onready var _overlay_body: Label = %OverlayBody
@onready var _overlay_primary: Button = %OverlayPrimary
@onready var _overlay_secondary: Button = %OverlaySecondary

var _match: FlipMatch = FlipMatch.new()
var _slots: Array[CardSlotView] = []
var _busy: bool = false


func _ready() -> void:
	UiTheme.apply(self)
	UiTheme.style_background_felt(_background)
	for label in [_level_label, _target_label, _score_label, _round_label, _hand_label]:
		UiTheme.style_label(label)
	UiTheme.style_label(_hint_label, true)
	UiTheme.style_label(_deck_label, true)
	UiTheme.style_button(_stand_button, UiTheme.Role.PRIMARY, 52.0)
	UiTheme.style_button(_overlay_primary, UiTheme.Role.PRIMARY, 48.0)
	UiTheme.style_button(_overlay_secondary, UiTheme.Role.TERTIARY, 44.0)

	_stand_button.pressed.connect(_on_stand_pressed)
	_overlay_primary.pressed.connect(_on_overlay_primary)
	_overlay_secondary.pressed.connect(_on_overlay_secondary)
	_overlay.visible = false

	_build_slots()
	_match.state_changed.connect(_refresh_hud)
	_match.card_flipped.connect(_on_card_flipped)
	_match.round_busted.connect(_on_round_busted)
	_match.round_settled.connect(_on_round_settled)
	_match.level_finished.connect(_on_level_finished)

	if not RunSession.has_active_run():
		RunSession.begin_run()
	var seed_value := RunSession.run_seed ^ (RunSession.level_index * 9973)
	_match.start_level(RunSession.level_index, seed_value)
	_sync_board()
	_refresh_hud()


func _build_slots() -> void:
	for child in _card_grid.get_children():
		child.queue_free()
	_slots.clear()
	for i in LevelCatalog.GRID_SIZE:
		var slot := CardSlotView.new()
		slot.slot_index = i
		slot.pressed_slot.connect(_on_slot_pressed)
		_card_grid.add_child(slot)
		_slots.append(slot)


func _sync_board() -> void:
	for i in _slots.size():
		var slot := _slots[i]
		var card: PokerCard = null
		var face := false
		if i < _match.slot_cards.size():
			card = _match.slot_cards[i]
			face = _match.slot_face_up[i] == 1
		slot.set_card_data(card, face)
		slot.interactive = _match.phase == FlipMatch.Phase.PLAYING and not face
		slot.modulate = Color.WHITE
		slot.scale = Vector2.ONE


func _refresh_hud() -> void:
	_level_label.text = LevelCatalog.level_title(_match.level_index)
	_target_label.text = "目标 %d" % _match.target
	_score_label.text = "本关 %d / %d" % [_match.level_score(), _match.target]
	_round_label.text = "第 %d / %d 轮" % [_match.round_index + 1, LevelCatalog.ROUNDS_PER_LEVEL]
	var hand := _match.hand_total()
	_hand_label.text = "本轮 %d" % hand
	if hand > 21:
		_hand_label.add_theme_color_override("font_color", UiTheme.COLOR_DANGER)
	elif hand >= 18:
		_hand_label.add_theme_color_override("font_color", UiTheme.COLOR_PRIMARY)
	else:
		_hand_label.add_theme_color_override("font_color", UiTheme.COLOR_TEXT)

	_deck_label.text = "牌堆 %d · 弃牌 %d" % [_match.deck.remaining(), _match.deck.discarded()]
	_stand_button.disabled = not _match.can_stand() or _busy
	_stand_button.visible = _match.phase == FlipMatch.Phase.PLAYING

	match _match.phase:
		FlipMatch.Phase.PLAYING:
			if _match.flipped_count() == 0:
				_hint_label.text = "点选盖牌翻开 · 尽量靠近 21 且不爆"
			else:
				_hint_label.text = "可继续翻牌，或提前停牌结算本轮"
		FlipMatch.Phase.ROUND_OVER:
			_hint_label.text = "本轮结束"
		FlipMatch.Phase.LEVEL_OVER:
			_hint_label.text = "本关结束"


func _on_slot_pressed(slot_index: int) -> void:
	if _busy or _match.phase != FlipMatch.Phase.PLAYING:
		return
	if not _match.can_flip(slot_index):
		return
	_match.flip(slot_index)


func _on_card_flipped(slot_index: int, _card: PokerCard, _hand_total: int) -> void:
	if slot_index >= 0 and slot_index < _slots.size():
		_slots[slot_index].set_card_data(_match.slot_cards[slot_index], false)
		_slots[slot_index].play_flip_to_face()
		_slots[slot_index].interactive = false
	_refresh_hud()


func _on_round_busted(_hand_total: int) -> void:
	_busy = true
	_stand_button.disabled = true
	for slot in _slots:
		slot.interactive = false
		slot.play_bust_shake()
		slot.modulate = Color(1.0, 0.55, 0.55, 1.0)
	_hint_label.text = "爆牌！本轮 0 分"
	_refresh_hud()
	await get_tree().create_timer(0.85).timeout
	_busy = false
	_advance_from_round()


func _on_round_settled(round_score: int, _level_score: int) -> void:
	## 爆牌由 _on_round_busted 推进；停牌在此推进。
	if round_score <= 0:
		return
	_busy = true
	_stand_button.disabled = true
	for slot in _slots:
		slot.interactive = false
	_hint_label.text = "本轮得分 +%d" % round_score
	_refresh_hud()
	await get_tree().create_timer(0.7).timeout
	_busy = false
	_advance_from_round()


func _advance_from_round() -> void:
	if _match.phase != FlipMatch.Phase.ROUND_OVER:
		return
	_match.advance_after_round()
	if _match.phase == FlipMatch.Phase.PLAYING:
		_sync_board()
	_refresh_hud()


func _on_level_finished(won: bool, level_score: int, target: int) -> void:
	_busy = true
	_stand_button.visible = false
	_overlay.visible = true
	if won:
		_overlay_title.text = "通关！"
		_overlay_body.text = "得分 %d ≥ 目标 %d" % [level_score, target]
		if LevelCatalog.is_final_level(_match.level_index):
			_overlay_primary.text = "回主菜单"
			_overlay_secondary.visible = false
		else:
			_overlay_primary.text = "下一关"
			_overlay_secondary.text = "回主菜单"
			_overlay_secondary.visible = true
	else:
		_overlay_title.text = "未达标"
		_overlay_body.text = "得分 %d < 目标 %d" % [level_score, target]
		_overlay_primary.text = "重试本关"
		_overlay_secondary.text = "回主菜单"
		_overlay_secondary.visible = true
	_refresh_hud()


func _on_stand_pressed() -> void:
	if _busy:
		return
	_match.stand()


func _on_overlay_primary() -> void:
	if _match.level_won:
		if LevelCatalog.is_final_level(_match.level_index):
			RunSession.clear_run()
			get_tree().change_scene_to_file(RunSession.MENU_SCENE)
			return
		if RunSession.advance_after_win():
			get_tree().change_scene_to_file(RunSession.MATCH_SCENE)
		else:
			RunSession.clear_run()
			get_tree().change_scene_to_file(RunSession.MENU_SCENE)
	else:
		RunSession.active = true
		get_tree().change_scene_to_file(RunSession.MATCH_SCENE)


func _on_overlay_secondary() -> void:
	RunSession.clear_run()
	get_tree().change_scene_to_file(RunSession.MENU_SCENE)
