class_name ChipShop
extends Control
## 关间可跳过；价格、余额和是否允许购买由整趟共享的筹码盘决定。

signal finished

var _rack: ChipRack
var _balance: Label
var _message: Label
var _owned: Dictionary[int, Label] = {}
var _offers: Dictionary[int, Button] = {}
var _next: Button


func open(rack: ChipRack, next_level: int) -> void:
	_rack = rack
	size = Vector2(357, 620)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	pivot_offset = size / 2
	UiTheme.panel(self, Rect2(Vector2.ZERO, size), Color("#381e1d"))
	UiTheme.panel(self, Rect2(10, 10, 337, 59), Color("#ba4018"))
	UiTheme.caption(self, "筹码商店", Rect2(10, 10, 337, 59), 27)
	UiTheme.picture(self, ChipThrow.COMMON, Rect2(61, 79, 38, 38))
	_balance = UiTheme.caption(self, "", Rect2(99, 78, 201, 38), 19, UiTheme.GOLD)
	UiTheme.caption(self, "翻牌前投出，每枚使对应花色得分翻倍", Rect2(0, 119, 357, 26), 15)
	for i in ChipRack.SUIT_KINDS.size():
		var kind: int = ChipRack.SUIT_KINDS[i]
		var x := 14 + (i % 2) * 169
		var y := 156 + floori(i / 2.0) * 159
		var tile := UiTheme.panel(self, Rect2(x, y, 160, 150), Color("#102736"), Color("#b5723d"))
		UiTheme.picture(tile, ChipThrow.texture_for(kind), Rect2(52, 6, 56, 56))
		_owned[kind] = UiTheme.caption(tile, "", Rect2(0, 62, 160, 27), 15)
		var buy := UiTheme.button(tile, "买入 · %d 通用" % ChipRack.SUIT_PRICE, Rect2(10, 94, 140, 46))
		buy.add_theme_font_size_override("font_size", 16)
		buy.pressed.connect(_buy.bind(kind))
		_offers[kind] = buy
	_message = UiTheme.caption(self, "同花色可叠加：1 枚 ×2，2 枚 ×4，3 枚 ×8", Rect2(0, 479, 357, 28), 15, UiTheme.GOLD)
	_next = UiTheme.button(self, "跳过商店，进入第 %d 关" % next_level, Rect2(19, 520, 319, 57))
	_next.pressed.connect(func(): finished.emit())
	UiTheme.caption(self, "救场需要留 1 枚未押的通用筹码", Rect2(0, 583, 357, 24), 13)
	_refresh()
	scale = Vector2(0.90, 0.90)
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.23).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _buy(kind: int) -> void:
	if _rack.buy(kind):
		_message.text = "已买入 1 枚%s筹码" % ChipRack.TITLES[kind]
		_next.text = "完成购买，进入下一关"
		_refresh()


func _refresh() -> void:
	_balance.text = "通用筹码余额   ×%d" % _rack.count(ChipRack.Kind.COMMON)
	for kind in _offers:
		_owned[kind].text = "%s    持有 %d" % [ChipRack.TITLES[kind], _rack.count(kind)]
		_offers[kind].disabled = not _rack.can_buy(kind)
