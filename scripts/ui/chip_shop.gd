class_name ChipShop
extends Control
## 关间可跳过；价格、余额和是否允许购买由整趟共享的筹码盘决定。

signal finished

var _rack: ChipRack
var _balance: Label
var _message: Label
var _icons: Array[TextureRect] = []
var _titles: Array[Label] = []
var _effects: Array[Label] = []
var _owned: Array[Label] = []
var _offers: Array[Button] = []
var _refresh_button: Button
var _next: Button


func open(rack: ChipRack, next_level: int) -> void:
	_rack = rack
	size = Vector2(357, 664)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	pivot_offset = size / 2
	UiTheme.panel(self, Rect2(Vector2.ZERO, size), Color("#381e1d"))
	UiTheme.panel(self, Rect2(10, 10, 337, 59), Color("#ba4018"))
	UiTheme.caption(self, "筹码商店", Rect2(10, 10, 337, 59), 27)
	UiTheme.picture(self, ChipThrow.COMMON, Rect2(61, 79, 38, 38))
	_balance = UiTheme.caption(self, "", Rect2(99, 78, 201, 38), 19, UiTheme.GOLD)
	_message = UiTheme.caption(self, "从 13 种筹码中随机上架 3 种", Rect2(0, 118, 357, 28), 15)
	for i in ChipRack.OFFER_COUNT:
		var tile := UiTheme.panel(self, Rect2(13, 156 + i * 117, 331, 107), Color("#102736"), Color("#b5723d"))
		_icons.append(UiTheme.picture(tile, null, Rect2(12, 12, 59, 59)))
		_owned.append(UiTheme.caption(tile, "", Rect2(3, 73, 76, 22), 13))
		_titles.append(UiTheme.caption(tile, "", Rect2(77, 11, 136, 34), 20, UiTheme.GOLD))
		_effects.append(UiTheme.caption(tile, "", Rect2(70, 43, 150, 53), 14))
		var buy := UiTheme.button(tile, "买入\n%d 通用" % ChipRack.PRICE, Rect2(227, 20, 92, 66))
		buy.add_theme_font_size_override("font_size", 16)
		buy.pressed.connect(_buy.bind(i))
		_offers.append(buy)
	_refresh_button = UiTheme.button(self, "", Rect2(19, 512, 319, 47), Color("#814022"))
	_refresh_button.pressed.connect(_reroll)
	_next = UiTheme.button(self, "跳过商店，进入第 %d 关" % next_level, Rect2(19, 571, 319, 53))
	_next.pressed.connect(func(): finished.emit())
	UiTheme.caption(self, "救场需要留 1 枚未押的通用筹码", Rect2(0, 629, 357, 24), 13)
	_refresh()
	scale = Vector2(0.90, 0.90)
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.23).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _buy(index: int) -> void:
	if index >= _rack.offers.size():
		return
	var kind := _rack.offers[index]
	if _rack.buy(kind):
		_message.text = "已买入 1 枚%s筹码" % ChipRack.TITLES[kind]
		_next.text = "完成购买，进入下一关"
		_refresh()


func _refresh() -> void:
	_balance.text = "通用筹码余额   ×%d" % _rack.count(ChipRack.Kind.COMMON)
	_refresh_button.text = "免费刷新  ·  剩 %d 次" % _rack.refreshes_left
	_refresh_button.disabled = _rack.refreshes_left == 0
	for i in _rack.offers.size():
		var kind := _rack.offers[i]
		_icons[i].texture = ChipThrow.texture_for(kind)
		_titles[i].text = ChipRack.TITLES[kind]
		_owned[i].text = "持有 %d" % _rack.count(kind)
		_effects[i].text = _effect(kind)
		_offers[i].disabled = not _rack.can_buy(kind)


func _reroll() -> void:
	if _rack.refresh_shop():
		_message.text = "已更新商品，购买不消耗刷新次数"
		_refresh()


func _effect(kind: int) -> String:
	if kind in ChipRack.SUIT_KINDS:
		return "对应牌分 ×2\n同花色可叠加"
	if kind in ChipRack.CONVERSIONS:
		return "选一张盖牌换色\n本趟保留 · 一次性"
	if kind == ChipRack.Kind.PAIR:
		return "出现相同牌面点数\n整轮得分 ×2"
	return "翻开牌全是该花色\n整轮得分 ×2"
