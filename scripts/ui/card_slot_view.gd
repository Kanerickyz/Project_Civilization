class_name CardSlotView
extends Control
## 容器只布局命中框。抬起、收拢、翻开、回落都作用于内部纸牌。

signal pressed_slot(slot_index: int)

const CARD_SIZE := Vector2(104, 140)
const BACK := preload("res://assets/poker/back.png")
const FACES := preload("res://assets/poker/faces.png")
const SUIT_OVERLAY := preload("res://assets/poker/suit_overlay.png")
const ATLAS_SUIT_COUNT := 4 # 原图四组纹理，只取黑桃与红桃的切片。

var slot_index: int
var interactive := false:
	set(value):
		interactive = value
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if value else CURSOR_ARROW

var _paper: TextureRect
var _motion: Tween
var _converted: TextureRect
var _enchanted: Panel
var _neighbor_enchanted: Panel
var _highlight: Panel
var _marker: Panel
var _bonus: Label


static func face(card: PokerCard) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = FACES
	var tile := Vector2(float(FACES.get_width()) / PokerCard.RANKS_PER_SUIT, float(FACES.get_height()) / ATLAS_SUIT_COUNT)
	texture.region = Rect2(Vector2(card.rank - 1, card.suit) * tile, tile)
	texture.filter_clip = true
	return texture


static func conversion_seal(suit: PokerCard.Suit) -> AtlasTexture:
	var foil := AtlasTexture.new()
	foil.atlas = SUIT_OVERLAY
	var tile := Vector2(float(SUIT_OVERLAY.get_width()) / ATLAS_SUIT_COUNT, SUIT_OVERLAY.get_height())
	foil.region = Rect2(Vector2(suit * tile.x, 0), tile)
	foil.filter_clip = true
	return foil


static func enchant_seal(parent: Control, rect: Rect2) -> Panel:
	var seal := UiTheme.panel(parent, rect, Color("#572a7a"), Color("#e7b5ff"))
	UiTheme.caption(seal, "减点", Rect2(Vector2.ZERO, rect.size), 12)
	return seal


static func neighbor_seal(parent: Control, rect: Rect2, text := "邻位") -> Panel:
	var seal := UiTheme.panel(parent, rect, Color("#15563e"), Color("#a0e9a1"))
	UiTheme.caption(seal, text, Rect2(Vector2.ZERO, rect.size), 12)
	return seal


func _ready() -> void:
	custom_minimum_size = CARD_SIZE
	var shadow := UiTheme.panel(self, Rect2(1, 3, 102, 138), Color("#46241b"), UiTheme.INK)
	shadow.modulate.a = 0.8
	_paper = UiTheme.picture(self, BACK, Rect2(Vector2.ZERO, CARD_SIZE))
	_converted = UiTheme.picture(_paper, null, Rect2(Vector2.ZERO, CARD_SIZE))
	_enchanted = enchant_seal(_paper, Rect2(31, 7, 42, 21))
	_neighbor_enchanted = neighbor_seal(_paper, Rect2(31, 87, 42, 21))
	_marker = UiTheme.panel(_paper, Rect2(22, 111, 60, 23), Color("#254c70"), UiTheme.GOLD)
	UiTheme.caption(_marker, "◆ 标记", Rect2(0, 0, 60, 23), 13)
	_highlight = UiTheme.panel(self, Rect2(-4, -5, 112, 150), Color.TRANSPARENT, UiTheme.GOLD)
	_bonus = UiTheme.caption(self, "", Rect2(0, 0, 104, 54), 34, UiTheme.GOLD)
	_bonus.add_theme_constant_override("outline_size", 9)
	_bonus.add_theme_color_override("font_outline_color", UiTheme.INK)
	_highlight.hide()
	_bonus.hide()
	mouse_entered.connect(_lift.bind(true))
	mouse_exited.connect(_lift.bind(false))


func _gui_input(event: InputEvent) -> void:
	if not interactive:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		pressed_slot.emit(slot_index)
	elif event is InputEventScreenTouch and event.pressed:
		accept_event()
		pressed_slot.emit(slot_index)


func _animate() -> Tween:
	if _motion and _motion.is_valid():
		_motion.kill()
	_motion = create_tween()
	return _motion


func _lift(raised: bool) -> void:
	if interactive:
		var tween := _animate().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(_paper, "position:y", -6.0 if raised else 0.0, 0.14)
		tween.parallel().tween_property(_paper, "rotation", -0.035 if raised else 0.0, 0.14)


func deal(marked: bool) -> void:
	interactive = false
	_converted.hide()
	_enchanted.hide()
	_neighbor_enchanted.hide()
	_marker.visible = marked
	_paper.texture = BACK
	_paper.scale = Vector2(0.85, 0.85)
	_paper.rotation = -0.08
	_paper.position = Vector2(-6, -20)
	modulate.a = 0.0
	var tween := _animate()
	tween.tween_interval(slot_index * 0.025)
	tween.tween_property(self, "modulate:a", 1.0, 0.11)
	tween.parallel().tween_property(_paper, "position", Vector2.ZERO, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_paper, "scale", Vector2.ONE, 0.21)
	tween.parallel().tween_property(_paper, "rotation", 0.0, 0.21)


func _reveal(card: PokerCard) -> void:
	_paper.texture = face(card)
	_enchanted.visible = card.enchanted
	_neighbor_enchanted.visible = card.neighbor_enchanted
	_converted.visible = card.converted
	if not card.converted:
		return
	# 覆盖层只保留目标花色牌面的两个角标。复用同一个节点，不叠加旧印记。
	_converted.texture = conversion_seal(card.suit)


func play_flip(card: PokerCard) -> void:
	interactive = false
	_converted.hide()
	z_index = 1
	var tilt := -0.09 if slot_index % 2 == 0 else 0.09
	var tween := _animate().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(_paper, "position:y", -14.0, 0.11)
	tween.parallel().tween_property(_paper, "rotation", tilt, 0.11)
	tween.parallel().tween_property(_paper, "scale", Vector2(1.06, 1.06), 0.09)
	tween.tween_property(_paper, "scale", Vector2(0.02, 1.12), 0.07).set_ease(Tween.EASE_IN)
	tween.tween_callback(_reveal.bind(card))
	tween.tween_property(_paper, "scale", Vector2(1.09, 1.05), 0.09)
	tween.parallel().tween_property(_paper, "rotation", -tilt * 0.6, 0.09)
	tween.tween_property(_paper, "position:y", 0.0, 0.18).set_trans(Tween.TRANS_BACK)
	tween.parallel().tween_property(_paper, "rotation", 0.0, 0.18).set_trans(Tween.TRANS_BACK)
	tween.parallel().tween_property(_paper, "scale", Vector2.ONE, 0.17).set_trans(Tween.TRANS_BACK)
	tween.tween_callback(func(): z_index = 0)


func pulse() -> void:
	z_index = 1
	var tilt := 0.065 if slot_index % 2 else -0.065
	var tween := _animate().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_paper, "position:y", -9.0, 0.12)
	tween.parallel().tween_property(_paper, "rotation", tilt, 0.12)
	tween.parallel().tween_property(_paper, "scale", Vector2(1.08, 1.08), 0.12)
	tween.tween_property(_paper, "position:y", 0.0, 0.21)
	tween.parallel().tween_property(_paper, "rotation", 0.0, 0.21)
	tween.parallel().tween_property(_paper, "scale", Vector2.ONE, 0.21)
	tween.tween_callback(func(): z_index = 0)


func pop_points(points_tenths: int) -> void:
	pulse()
	_highlight.show()
	_bonus.text = "+" + BlackjackScore.display_tenths(points_tenths)
	_bonus.show()
	var tween := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_bonus, "position:y", 4.0, 0.18).from(44.0)
	tween.parallel().tween_property(_bonus, "scale", Vector2.ONE, 0.16).from(Vector2(0.4, 0.4))
	tween.tween_interval(0.13)
	tween.tween_property(_bonus, "scale", Vector2.ZERO, 0.08)
	tween.tween_callback(_bonus.hide)
	tween.tween_callback(_highlight.hide)


func collect() -> void:
	interactive = false
	z_index = 0
	var tween := _animate()
	tween.tween_property(_paper, "scale", Vector2(0.88, 0.88), 0.15)
	tween.parallel().tween_property(self, "modulate:a", 0.0, 0.15)
