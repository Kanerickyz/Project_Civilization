class_name DeckView
extends Control
## 只读取公开快照，不接触发牌顺序或牌桌槽位。

signal closed

const SUITS := preload("res://assets/poker/deck_suits.png")


func open(entries: Array[FlipMatch.DeckEntry]) -> void:
	size = Vector2(367, 718)
	set_anchors_and_offsets_preset(PRESET_CENTER, PRESET_MODE_KEEP_SIZE)
	pivot_offset = size / 2
	UiTheme.panel(self, Rect2(Vector2.ZERO, size), Color("#132331"))
	UiTheme.panel(self, Rect2(10, 10, 347, 55), Color("#b53c16"))
	UiTheme.caption(self, "牌库  ·  %d 张" % entries.size(), Rect2(10, 10, 347, 55), 25)
	var counts := [0, 0, 0]
	for i in entries.size():
		var entry := entries[i]
		counts[entry.state] += 1
		var offset := i % 13
		var x := 15 + offset * 49 if offset < 7 else 39 + (offset - 7) * 49
		var y := 109 + floori(i / 13.0) * 129 + (60 if offset >= 7 else 0)
		_card(entry, Vector2(x, y))
	var labels := ["未见", "已翻", "弃牌"]
	var inks := [UiTheme.CREAM, UiTheme.GOLD, Color("#adb5bf")]
	for i in labels.size():
		UiTheme.caption(self, "%s %d" % [labels[i], counts[i]], Rect2(9 + i * 116, 70, 116, 31), 16, inks[i])
	UiTheme.caption(self, "未见包含盖牌和牌堆，暗换花色在翻开或弃置后更新", Rect2(0, 616, 367, 30), 13)
	var close := UiTheme.button(self, "返回牌桌", Rect2(26, 651, 315, 49))
	close.pressed.connect(func(): closed.emit(), CONNECT_ONE_SHOT)
	scale = Vector2(0.92, 0.92)
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _card(entry: FlipMatch.DeckEntry, pos: Vector2) -> void:
	var discarded := entry.state == FlipMatch.DeckEntry.State.DISCARDED
	var revealed := entry.state == FlipMatch.DeckEntry.State.REVEALED
	var fill := Color("#9ca3ab") if discarded else UiTheme.CREAM
	var edge := UiTheme.GOLD if revealed else fill.darkened(0.18)
	var paper := UiTheme.panel(self, Rect2(pos, Vector2(43, 54)))
	var frame := UiTheme.frame(fill, edge, 5)
	frame.shadow_size = 0
	if revealed:
		frame.bg_color = Color("#ffd46a")
		frame.set_border_width_all(3)
	paper.add_theme_stylebox_override("panel", frame)
	var ink := Color("#bc2924") if entry.card.is_red() else Color("#14283a")
	var rank := UiTheme.caption(paper, entry.card.rank_label(), Rect2(0, 1, 43, 26), 19, ink)
	rank.add_theme_constant_override("shadow_offset_y", 0)
	if entry.card.converted:
		rank.position.x -= 7
		var seal := UiTheme.panel(paper, Rect2(25, 2, 17, 20), Color("#006164"))
		UiTheme.caption(seal, "改", Rect2(0, 0, 17, 19), 12)
	var pip := AtlasTexture.new()
	pip.atlas = SUITS
	var side := pip.atlas.get_height()
	pip.region = Rect2(entry.card.suit * side, 0, side, side)
	UiTheme.picture(paper, pip, Rect2(11, 28, 21, 21))
	if discarded:
		paper.modulate = Color(0.95, 0.95, 0.95, 0.75)
