extends Control
## 只显示公开清单和匿名牌背；不读取槽位，也不把清单中的牌飞入九宫格。

const READ_SECONDS := 2.65
const BACK_SIZE := Vector2(70, 94)


func play(hand: Array[FlipMatch.DeckEntry]) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var panel := UiTheme.panel(self, Rect2(13, 205, 367, 371), Color("#142631"), Color("#e8b565"))
	var banner := UiTheme.panel(panel, Rect2(10, 10, 347, 57), Color("#a4341a"), UiTheme.GOLD)
	var title := UiTheme.caption(banner, "本轮 9 张", Rect2(0, 0, 347, 57), 28)
	UiTheme.caption(panel, "仅展示牌面，不对应翻牌位置", Rect2(0, 74, 367, 31), 17)
	var row := Control.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	panel.add_child(row)
	DeckView.add_hand_list(row, hand, Vector2(9, 125), false)
	var note := UiTheme.caption(panel, "稍后自动盖牌洗位", Rect2(0, 326, 367, 30), 17, UiTheme.GOLD)

	var intro := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	intro.tween_property(panel, "modulate:a", 1.0, 0.16).from(0.0)
	intro.tween_interval(READ_SECONDS)
	intro.tween_property(row, "modulate:a", 0.0, 0.12)
	await intro.finished
	row.hide()
	title.text = "洗牌中"
	note.text = "正在随机分配九宫格位置"
	await _shuffle_backs(panel)


func _shuffle_backs(panel: Control) -> void:
	var center := (panel.size - BACK_SIZE) / 2 + Vector2(0, 14)
	var spread := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var gather := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	gather.stop()
	for i in 5:
		var offset := i - 2
		var back := UiTheme.picture(panel, CardSlotView.BACK, Rect2(center, BACK_SIZE))
		back.rotation = offset * 0.045
		spread.tween_property(back, "position", center + Vector2(offset * 46, absf(offset) * 7), 0.20)
		spread.tween_property(back, "rotation", offset * 0.16, 0.20)
		gather.tween_property(back, "position", center + Vector2(-offset * 2, offset), 0.24)
		gather.tween_property(back, "rotation", -offset * 0.045, 0.24)
	await spread.finished
	gather.play()
	await gather.finished
	var out := create_tween()
	out.tween_property(panel, "modulate:a", 0.0, 0.10)
	await out.finished
