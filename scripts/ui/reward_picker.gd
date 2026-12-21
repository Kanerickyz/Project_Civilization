class_name RewardPicker
extends Control
## 只展示本节点候选或已选择的九张预览。决定何时发牌由 FlipMatch 负责。

signal reward_chosen(kind: RoundRewards.Kind)
signal card_chosen(index: int)

const Kind := RoundRewards.Kind
const PAPER_SIZE := Vector2(59, 80)

var _header: Panel
var _panel: Panel
var _card_buttons: Array[Button] = []
var _faces: Array[TextureRect] = []
var _seals: Array[TextureRect] = []
var _originals: Array[PokerCard] = []
var _selected := -1
var _preview_kind := Kind.NONE
var _preview_caption: Label
var _confirm: Button


func show_offers(offers: Array[RoundRewards.Kind], next_hand: String, previous_hand: String) -> void:
	_build_panel(Vector2(351, 508), "选一个奖励", next_hand)
	UiTheme.caption(_panel, previous_hand, Rect2(12, 118, 327, 30), 16, UiTheme.CREAM)
	for i in offers.size():
		var kind := offers[i]
		var y := 155 + 111 * i
		var option := UiTheme.button(_panel, "", Rect2(14, y, 323, 99),
				Color("#155c60") if RoundRewards.needs_card(kind) else Color("#214670"))
		option.name = "Reward%d" % i
		var tag := "牌库选一张" if RoundRewards.needs_deck_card(kind) else "下手一次"
		if not RoundRewards.needs_card(kind):
			tag = "整趟持续"
		UiTheme.caption(option, tag, Rect2(227, 9, 87, 30), 13, UiTheme.GOLD)
		var title := UiTheme.caption(option, RoundRewards.title(kind), Rect2(14, 8, 217, 35), 21)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var detail := UiTheme.caption(option, RoundRewards.description(kind), Rect2(14, 40, 295, 45), 15)
		detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		option.pressed.connect(func(): reward_chosen.emit(kind))


func show_preview(kind: RoundRewards.Kind, cards: Array[PokerCard], next_hand: String) -> void:
	_preview_kind = kind
	_originals = cards
	_build_panel(Vector2(351, 462), RoundRewards.title(kind), next_hand)
	var instruction := "选一张牌标记；发成盖牌后仍可认出" if kind == Kind.MARK else "选一张牌改色；选同色只留改色印记"
	var guide := UiTheme.caption(_panel, instruction, Rect2(13, 114, 325, 29), 14, UiTheme.CREAM)
	guide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for i in cards.size():
		var pos := Vector2(11 + i * 66, 153) if i < 5 else Vector2(44 + (i - 5) * 66, 248)
		var card_button := Button.new()
		card_button.name = "PreviewCard%d" % i
		card_button.position = pos
		card_button.size = PAPER_SIZE + Vector2(6, 6)
		card_button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		card_button.add_theme_stylebox_override("focus", UiTheme.frame(Color.TRANSPARENT, UiTheme.SCORE_BLUE, 5))
		_panel.add_child(card_button)
		_card_buttons.append(card_button)
		_faces.append(UiTheme.picture(card_button, CardSlotView.face(cards[i]), Rect2(Vector2(3, 3), PAPER_SIZE)))
		_seals.append(UiTheme.picture(card_button, CardSlotView.conversion_seal(cards[i].suit), Rect2(Vector2(3, 3), PAPER_SIZE)))
		if cards[i].enchanted:
			CardSlotView.enchant_seal(card_button, Rect2(12, 8, 42, 21))
		if cards[i].neighbor_enchanted:
			CardSlotView.neighbor_seal(card_button, Rect2(12, 53, 42, 21))
		card_button.pressed.connect(_select.bind(i))
		_style_card(i, false)
		_seals[i].visible = cards[i].converted
	_preview_caption = UiTheme.caption(_panel, "确认后会洗位，本清单不对应发牌位置", Rect2(8, 343, 335, 30), 15, UiTheme.GOLD)
	_confirm = UiTheme.button(_panel, "确认并发牌", Rect2(22, 394, 307, 52), Color("#92601b"))
	_confirm.disabled = true
	_confirm.pressed.connect(func(): card_chosen.emit(_selected))


func _build_panel(dimensions: Vector2, title: String, destination: String) -> void:
	size = dimensions
	set_anchors_and_offsets_preset(PRESET_CENTER, PRESET_MODE_KEEP_SIZE)
	pivot_offset = size / 2.0
	_panel = UiTheme.panel(self, Rect2(Vector2.ZERO, dimensions), Color("#192734"), Color("#f9c86d"))
	_header = UiTheme.panel(_panel, Rect2(10, 10, 331, 72), Color("#a4341a"), UiTheme.GOLD)
	var title_label := UiTheme.caption(_header, title, Rect2(0, 0, 331, 72), 31)
	title_label.add_theme_constant_override("outline_size", 4)
	title_label.add_theme_color_override("font_outline_color", UiTheme.INK)
	UiTheme.caption(_panel, destination, Rect2(9, 86, 333, 30), 18, UiTheme.GOLD)
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.22).from(Vector2(0.94, 0.94)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _select(index: int) -> void:
	if _selected >= 0:
		var previous := _originals[_selected]
		_faces[_selected].texture = CardSlotView.face(previous)
		_seals[_selected].texture = CardSlotView.conversion_seal(previous.suit)
		_seals[_selected].visible = previous.converted
		_style_card(_selected, false)
	_selected = index
	_style_card(index, true)
	var card := _originals[index]
	if _preview_kind == Kind.MARK:
		_preview_caption.text = "◆ 将标记 %s" % card.face_label()
	else:
		var suit: PokerCard.Suit = RoundRewards.CONVERSIONS[_preview_kind]
		var changed := PokerCard.new(suit, card.rank)
		_faces[index].texture = CardSlotView.face(changed)
		_seals[index].texture = CardSlotView.conversion_seal(suit)
		_seals[index].show()
		if changed.suit == card.suit:
			_preview_caption.text = "已选 %s · 花色不变，保留改色印记" % card.face_label()
		else:
			_preview_caption.text = "已选 %s → %s" % [card.face_label(), changed.face_label()]
	_confirm.disabled = false


func _style_card(index: int, selected: bool) -> void:
	var fill := UiTheme.GOLD if selected else UiTheme.INK
	var frame := UiTheme.frame(fill, fill, 5)
	for state in ["normal", "hover", "pressed"]:
		_card_buttons[index].add_theme_stylebox_override(state, frame)
