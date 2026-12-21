class_name DeckView
extends Control
## 只读取公开快照，不接触发牌顺序或牌桌槽位。

signal closed
signal card_selected(id: int)

const SUITS := preload("res://assets/poker/deck_suits.png")
const Kind := RoundRewards.Kind

var _selection := Kind.NONE
var _caption: Label
var _confirm: Button
var _selected_id := -1
var _selected_frame: Button
var _selectable := UiTheme.frame(Color("#291c2c"), Color("#946b9e"), 5)
var _selected := UiTheme.frame(Color("#642b39"), UiTheme.GOLD, 5)


func open(entries: Array[FlipMatch.DeckEntry], selection: RoundRewards.Kind = Kind.NONE) -> void:
	_selection = selection
	size = Vector2(367, 718)
	set_anchors_and_offsets_preset(PRESET_CENTER, PRESET_MODE_KEEP_SIZE)
	pivot_offset = size / 2
	UiTheme.panel(self, Rect2(Vector2.ZERO, size), Color("#132331"))
	UiTheme.panel(self, Rect2(10, 10, 347, 55), Color("#b53c16"))
	var title := "牌库" if _selection == Kind.NONE else RoundRewards.title(_selection)
	UiTheme.caption(self, "%s  ·  %d 张" % [title, entries.size()], Rect2(10, 10, 347, 55), 25)
	var counts := [0, 0, 0]
	for entry in entries:
		counts[entry.state] += 1
		var id := entry.card.identity()
		var offset := id % 13
		var x := 15 + offset * 49 if offset < 7 else 39 + (offset - 7) * 49
		var y := 109 + floori(id / 13.0) * 129 + (60 if offset >= 7 else 0)
		_card(entry, Vector2(x, y))
	if _selection == Kind.NONE:
		var labels := ["未见", "已翻", "弃牌"]
		var inks := [UiTheme.CREAM, UiTheme.GOLD, Color("#adb5bf")]
		for i in labels.size():
			UiTheme.caption(self, "%s %d" % [labels[i], counts[i]], Rect2(9 + i * 116, 70, 116, 31), 16, inks[i])
		UiTheme.caption(self, "未见含盖牌和牌堆；「改」是改色，「魔」是附魔", Rect2(0, 616, 367, 30), 13)
		var close := UiTheme.button(self, "返回牌桌", Rect2(26, 651, 315, 49))
		close.pressed.connect(func(): closed.emit(), CONNECT_ONE_SHOT)
	else:
		var rule := "从牌库选一张 · 爆牌点扣除牌点，计分照常" if _selection == Kind.ENCHANT else "从牌库选一张 · 本趟永久移除，至少留九张"
		UiTheme.caption(self, rule, Rect2(0, 70, 367, 31), 14, UiTheme.GOLD)
		_caption = UiTheme.caption(self, "按原牌面排列，不显示下一手或抽牌顺序", Rect2(6, 616, 355, 30), 14, UiTheme.GOLD)
		var action := "确认附魔" if _selection == Kind.ENCHANT else "确认永久撕毁"
		var fill := Color("#6a358e") if _selection == Kind.ENCHANT else UiTheme.ACTION_RED
		_confirm = UiTheme.button(self, action, Rect2(26, 651, 315, 49), fill)
		_confirm.name = "ConfirmDeckCard"
		_confirm.disabled = true
		_confirm.pressed.connect(func(): card_selected.emit(_selected_id))
	scale = Vector2(0.92, 0.92)
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _card(entry: FlipMatch.DeckEntry, pos: Vector2) -> void:
	var card := entry.card
	var discarded := _selection == Kind.NONE and entry.state == FlipMatch.DeckEntry.State.DISCARDED
	var revealed := _selection == Kind.NONE and entry.state == FlipMatch.DeckEntry.State.REVEALED
	var forbidden := _selection == Kind.ENCHANT and card.enchanted
	var fill := Color("#9ca3ab") if discarded else UiTheme.CREAM
	if forbidden:
		fill = Color("#c4aad6")
	var edge := UiTheme.GOLD if revealed else fill.darkened(0.18)
	var parent: Control = self
	if _selection != Kind.NONE:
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
		parent = pick
		pos = Vector2(3, 3)
	var paper := UiTheme.panel(parent, Rect2(pos, Vector2(43, 54)))
	var frame := UiTheme.frame(fill, edge, 5)
	frame.shadow_size = 0
	if revealed:
		frame.bg_color = Color("#ffd46a")
		frame.set_border_width_all(3)
	paper.add_theme_stylebox_override("panel", frame)
	var ink := Color("#bc2924") if card.is_red() else Color("#14283a")
	var rank := UiTheme.caption(paper, card.rank_label(), Rect2(0, 1, 43, 26), 19, ink)
	rank.add_theme_constant_override("shadow_offset_y", 0)
	if card.converted or card.enchanted:
		rank.position.x -= 7
	if card.converted:
		var seal := UiTheme.panel(paper, Rect2(25, 2, 17, 20), Color("#006164"))
		UiTheme.caption(seal, "改", Rect2(0, 0, 17, 19), 12)
	var pip := AtlasTexture.new()
	pip.atlas = SUITS
	var side := pip.atlas.get_height()
	pip.region = Rect2(card.suit * side, 0, side, side)
	UiTheme.picture(paper, pip, Rect2(11, 28, 21, 21))
	if card.enchanted:
		var seal := UiTheme.panel(paper, Rect2(26, 24 if card.converted else 2, 16, 20), Color("#572a7a"), Color("#e7b5ff"))
		UiTheme.caption(seal, "魔", Rect2(0, 0, 16, 19), 11)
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
