class_name DeckView
extends Control
## 只读取公开快照，不接触发牌顺序或牌桌槽位。

signal closed
signal card_selected(id: int)

const SUITS := preload("res://assets/poker/deck_suits.png")
const Kind := RoundRewards.Kind
const LIBRARY_GROUP_HEIGHT := 195
const LIBRARY_ROW_HEIGHT := 72

var _selection := Kind.NONE
var _caption: Label
var _confirm: Button
var _selected_id := -1
var _selected_frame: Button
var _hand_tab: Button
var _deck_tab: Button
var _hand_page: Control
var _deck_page: Control
var _selectable := UiTheme.frame(Color("#291c2c"), Color("#946b9e"), 5)
var _selected := UiTheme.frame(Color("#642b39"), UiTheme.GOLD, 5)


func open_browser(hand: Array[FlipMatch.DeckEntry], entries: Array[FlipMatch.DeckEntry]) -> void:
	_build_shell("查看牌")
	var tabs := ButtonGroup.new()
	_hand_tab = _tab("本轮 9 张", "CurrentHandTab", 10, tabs, true)
	_deck_tab = _tab("整副牌组", "FullDeckTab", 186, tabs, false)
	_hand_page = Control.new()
	_hand_page.name = "CurrentHandPage"
	add_child(_hand_page)
	_deck_page = Control.new()
	_deck_page.name = "FullDeckPage"
	add_child(_deck_page)

	var counts := _counts(hand)
	UiTheme.caption(_hand_page, "已翻 %d 张  ·  未翻 %d 张" % [
		counts[FlipMatch.DeckEntry.State.REVEALED], counts[FlipMatch.DeckEntry.State.UNKNOWN]
	], Rect2(10, 159, 347, 39), 22, UiTheme.GOLD)
	UiTheme.caption(_hand_page, "按牌面列出，与九宫格位置无关", Rect2(10, 208, 347, 32), 16)
	add_hand_list(_hand_page, hand, Vector2(9, 260), true)
	UiTheme.caption(_hand_page, "「改」改色  ·  「减」减点附魔  ·  「邻」邻位附魔", Rect2(10, 533, 347, 31), 15)

	counts = _counts(entries)
	var labels := ["共 %d 张" % entries.size(), "未见 %d" % counts[0], "已翻 %d" % counts[1], "弃牌 %d" % counts[2]]
	var inks := [UiTheme.CREAM, UiTheme.CREAM, UiTheme.GOLD, Color("#adb5bf")]
	for i in labels.size():
		UiTheme.caption(_deck_page, labels[i], Rect2(10 + i * 86, 121, 86, 31), 16, inks[i])
	var scroll := ScrollContainer.new()
	scroll.name = "FullDeckScroll"
	scroll.position = Vector2(10, 158)
	scroll.size = Vector2(347, 452)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_deck_page.add_child(scroll)
	var rows := Control.new()
	rows.custom_minimum_size = Vector2(330, LIBRARY_GROUP_HEIGHT * PokerCard.Suit.size())
	rows.mouse_filter = MOUSE_FILTER_IGNORE
	scroll.add_child(rows)
	_add_suit_headers(rows, entries, Vector2.ZERO)
	for entry in entries:
		_paint_card(rows, _library_position(entry.card.identity(), 47), Vector2(43, 54),
				entry, entry.state == FlipMatch.DeckEntry.State.DISCARDED)
	UiTheme.caption(_deck_page, "未见含盖牌和牌堆；「改」改色 ·「减」减点 ·「邻」邻位", Rect2(0, 616, 367, 30), 13)

	_set_tab(true)
	var close := UiTheme.button(self, "返回牌桌", Rect2(26, 651, 315, 49))
	close.name = "CloseDeckBrowser"
	close.pressed.connect(func(): closed.emit())
	close.grab_focus()


func open_selection(entries: Array[FlipMatch.DeckEntry], selection: RoundRewards.Kind) -> void:
	_selection = selection
	_build_shell("%s  ·  %d 张" % [RoundRewards.title(_selection), entries.size()])
	var origin := Vector2(11, 124)
	_add_suit_headers(self, entries, origin)
	for entry in entries:
		var pos := _library_position(entry.card.identity(), 49) + origin
		_pickable_card(entry, pos)
	var rule := UiTheme.caption(self, RoundRewards.description(selection), Rect2(10, 66, 347, 39), 14, UiTheme.GOLD)
	rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption = UiTheme.caption(self, "按原牌面排列，不显示下一手或抽牌顺序", Rect2(6, 616, 355, 30), 14, UiTheme.GOLD)
	var action := "确认" + RoundRewards.title(selection).trim_suffix("一张牌")
	var fill := UiTheme.ACTION_RED
	if selection == Kind.ENCHANT:
		fill = Color("#6a358e")
	elif selection == Kind.NEIGHBOR_ENCHANT:
		fill = Color("#15563e")
	_confirm = UiTheme.button(self, action, Rect2(26, 651, 315, 49), fill)
	_confirm.name = "ConfirmDeckCard"
	_confirm.disabled = true
	_confirm.pressed.connect(func(): card_selected.emit(_selected_id))


func _build_shell(title: String) -> void:
	size = Vector2(367, 718)
	set_anchors_and_offsets_preset(PRESET_CENTER, PRESET_MODE_KEEP_SIZE)
	pivot_offset = size / 2
	UiTheme.panel(self, Rect2(Vector2.ZERO, size), Color("#132331"))
	UiTheme.panel(self, Rect2(10, 10, 347, 55), Color("#b53c16"))
	UiTheme.caption(self, title, Rect2(10, 10, 347, 55), 25)
	scale = Vector2(0.94, 0.94)
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _tab(text: String, tab_name: String, x: float, tabs: ButtonGroup, hand: bool) -> Button:
	var button := UiTheme.button(self, text, Rect2(x, 74, 171, 43), Color("#294759"))
	button.name = tab_name
	button.toggle_mode = true
	button.button_group = tabs
	button.add_theme_stylebox_override("focus", UiTheme.frame(Color.TRANSPARENT, UiTheme.CREAM, 8))
	button.add_theme_stylebox_override("pressed", UiTheme.frame(Color("#8d5121"), UiTheme.GOLD, 8))
	button.add_theme_stylebox_override("hover_pressed", button.get_theme_stylebox("pressed"))
	button.pressed.connect(_set_tab.bind(hand))
	return button


func _set_tab(hand: bool) -> void:
	var active := _hand_tab if hand else _deck_tab
	active.set_pressed_no_signal(true)
	_hand_page.visible = hand
	_deck_page.visible = not hand


func _unhandled_input(event: InputEvent) -> void:
	if _hand_page != null and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()


static func _counts(entries: Array[FlipMatch.DeckEntry]) -> Array[int]:
	var counts: Array[int] = [0, 0, 0]
	for entry in entries:
		counts[entry.state] += 1
	return counts


static func _add_suit_headers(parent: Control, entries: Array[FlipMatch.DeckEntry], origin: Vector2) -> void:
	var counts := PackedInt32Array([0, 0])
	for entry in entries:
		counts[floori(float(entry.card.identity()) / PokerCard.RANKS_PER_SUIT)] += 1
	for suit: PokerCard.Suit in PokerCard.Suit.values():
		var label := UiTheme.caption(parent, "%s原牌  ·  %d 张" % [PokerCard.SUIT_NAMES[suit], counts[suit]],
				Rect2(origin + Vector2(4, suit * LIBRARY_GROUP_HEIGHT), Vector2(328, 27)), 16, UiTheme.GOLD)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT


static func _library_position(id: int, step: int) -> Vector2:
	var offset := id % PokerCard.RANKS_PER_SUIT
	var x := 4.0 + offset * step if offset < 7 else 4.0 + step * 0.5 + (offset - 7) * step
	var y := 30 + floori(float(id) / PokerCard.RANKS_PER_SUIT) * LIBRARY_GROUP_HEIGHT
	y += LIBRARY_ROW_HEIGHT if offset >= 7 else 0
	return Vector2(x, y)


## 两行清单共用绘制方式；传入顺序是公开牌面排序，与槽位无关。
static func add_hand_list(parent: Control, hand: Array[FlipMatch.DeckEntry], origin: Vector2, show_states: bool) -> void:
	for i in hand.size():
		var pos := origin + Vector2(i * 71, 0) if i < 5 else origin + Vector2(35.5 + (i - 5) * 71, 106)
		_paint_card(parent, pos + Vector2(4, 0), Vector2(60, 76), hand[i])
		if show_states:
			var revealed := hand[i].state == FlipMatch.DeckEntry.State.REVEALED
			UiTheme.caption(parent, "已翻" if revealed else "未翻", Rect2(pos + Vector2(0, 77), Vector2(68, 23)),
					13, UiTheme.GOLD if revealed else Color("#cbd6df"))


func _pickable_card(entry: FlipMatch.DeckEntry, pos: Vector2) -> void:
	var card := entry.card
	var forbidden := not RoundRewards.has_deck_target(_selection, card)
	var pick := Button.new()
	pick.name = "DeckCard%d" % card.identity()
	pick.position = pos - Vector2(3, 3)
	pick.size = Vector2(49, 60)
	pick.disabled = forbidden
	pick.mouse_default_cursor_shape = CURSOR_ARROW if forbidden else CURSOR_POINTING_HAND
	pick.tooltip_text = "原牌面 %s · 当前 %s" % [card.original_face_label(), card.face_label()]
	pick.add_theme_stylebox_override("focus", UiTheme.frame(Color.TRANSPARENT, UiTheme.SCORE_BLUE, 5))
	pick.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
	_style_pick(pick, false)
	pick.pressed.connect(_pick.bind(card, pick))
	add_child(pick)
	_paint_card(pick, Vector2(3, 3), Vector2(43, 54), entry, false, forbidden, false)


static func _paint_card(parent: Control, pos: Vector2, dimensions: Vector2, entry: FlipMatch.DeckEntry,
		discarded := false, forbidden := false, show_revealed := true) -> void:
	var card := entry.card
	var revealed := show_revealed and entry.state == FlipMatch.DeckEntry.State.REVEALED
	var fill := Color("#c4aad6") if forbidden else (Color("#9ca3ab") if discarded else UiTheme.CREAM)
	var edge := UiTheme.GOLD if revealed else fill.darkened(0.18)
	var paper := UiTheme.panel(parent, Rect2(pos, dimensions))
	var frame := UiTheme.frame(fill, edge, 5)
	frame.shadow_size = 0
	if revealed:
		frame.bg_color = Color("#ffd46a")
		frame.set_border_width_all(3)
	paper.add_theme_stylebox_override("panel", frame)
	var ink := Color("#bc2924") if card.is_red() else Color("#14283a")
	var wide := dimensions.x > 43
	var rank := UiTheme.caption(paper, card.rank_label(), Rect2(0, 2, dimensions.x, 34 if wide else 26),
			26 if wide else 19, ink)
	rank.add_theme_constant_override("shadow_offset_y", 0)
	if card.converted or card.enchanted or card.neighbor_enchanted:
		rank.position.x -= 7
	var seal_y := 2.0
	if card.converted:
		var seal := UiTheme.panel(paper, Rect2(dimensions.x - 17, seal_y, 16, 16), Color("#006164"))
		UiTheme.caption(seal, "改", Rect2(0, 0, 16, 16), 12)
		seal_y += 17
	var pip := AtlasTexture.new()
	pip.atlas = SUITS
	var side := pip.atlas.get_height()
	pip.region = Rect2(card.suit * side, 0, side, side)
	var pip_size := 28 if wide else 21
	var pip_x := (dimensions.x - pip_size) / 2 - (6 if card.converted or card.enchanted or card.neighbor_enchanted else 0)
	UiTheme.picture(paper, pip, Rect2(pip_x, 37 if wide else 28, pip_size, pip_size))
	if card.enchanted:
		var seal := UiTheme.panel(paper, Rect2(dimensions.x - 17, seal_y, 16, 16), Color("#572a7a"), Color("#e7b5ff"))
		UiTheme.caption(seal, "减", Rect2(0, 0, 16, 16), 12)
		seal_y += 17
	if card.neighbor_enchanted:
		CardSlotView.neighbor_seal(paper, Rect2(dimensions.x - 17, seal_y, 16, 16), "邻")
	if discarded:
		paper.modulate = Color(0.95, 0.95, 0.95, 0.75)


func _pick(card: PokerCard, button: Button) -> void:
	if _selected_frame != null:
		_style_pick(_selected_frame, false)
	_selected_frame = button
	_selected_id = card.identity()
	_style_pick(button, true)
	var face_text := card.face_label()
	if card.converted:
		face_text += "（原牌面 %s）" % card.original_face_label()
	_caption.text = "已选 " + face_text
	_confirm.disabled = false


func _style_pick(button: Button, selected: bool) -> void:
	for state in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state, _selected if selected else _selectable)
