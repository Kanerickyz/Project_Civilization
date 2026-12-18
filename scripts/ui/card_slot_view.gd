class_name CardSlotView
extends Control
## 单格扑克牌：盖牌 / 翻面；小丑牌味缩放弹跳。


signal pressed_slot(slot_index: int)

const CARD_SIZE := Vector2(96, 132)

var slot_index: int = 0
var face_up: bool = false
var card: PokerCard = null
var interactive: bool = true

var _face: Panel
var _back: Panel
var _rank_label: Label
var _suit_label: Label
var _center_suit: Label
var _flip_tween: Tween


func _ready() -> void:
	custom_minimum_size = CARD_SIZE
	size = CARD_SIZE
	pivot_offset = CARD_SIZE * 0.5
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	_refresh()
	gui_input.connect(_on_gui_input)


func set_card_data(p_card: PokerCard, p_face_up: bool) -> void:
	card = p_card
	face_up = p_face_up
	_refresh()


func play_flip_to_face() -> void:
	if face_up:
		return
	face_up = true
	if _flip_tween != null and _flip_tween.is_valid():
		_flip_tween.kill()
	_flip_tween = create_tween()
	_flip_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	scale = Vector2(1.0, 1.0)
	_flip_tween.tween_property(self, "scale", Vector2(0.08, 1.05), 0.08)
	_flip_tween.tween_callback(_refresh)
	_flip_tween.tween_property(self, "scale", Vector2(1.08, 1.08), 0.12)
	_flip_tween.tween_property(self, "scale", Vector2.ONE, 0.08)


func play_bust_shake() -> void:
	if _flip_tween != null and _flip_tween.is_valid():
		_flip_tween.kill()
	_flip_tween = create_tween()
	var origin := position
	_flip_tween.tween_property(self, "position", origin + Vector2(6, 0), 0.04)
	_flip_tween.tween_property(self, "position", origin + Vector2(-6, 0), 0.04)
	_flip_tween.tween_property(self, "position", origin, 0.04)


func _build() -> void:
	_back = Panel.new()
	_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_back)

	_face = Panel.new()
	_face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_face)

	_rank_label = Label.new()
	_rank_label.position = Vector2(8, 6)
	_rank_label.add_theme_font_size_override("font_size", 22)
	_face.add_child(_rank_label)

	_suit_label = Label.new()
	_suit_label.position = Vector2(8, 30)
	_suit_label.add_theme_font_size_override("font_size", 18)
	_face.add_child(_suit_label)

	_center_suit = Label.new()
	_center_suit.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_center_suit.offset_left = -24
	_center_suit.offset_top = -24
	_center_suit.offset_right = 24
	_center_suit.offset_bottom = 24
	_center_suit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center_suit.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_center_suit.add_theme_font_size_override("font_size", 36)
	_face.add_child(_center_suit)

	_style_back()
	_style_face(false)


func _style_back() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.18, 0.22, 0.48, 1.0)
	box.border_color = Color(0.92, 0.78, 0.28, 1.0)
	box.set_border_width_all(3)
	box.set_corner_radius_all(10)
	box.shadow_color = Color(0, 0, 0, 0.35)
	box.shadow_size = 4
	box.shadow_offset = Vector2(0, 3)
	_back.add_theme_stylebox_override("panel", box)


func _style_face(is_red: bool) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.97, 0.95, 0.90, 1.0)
	box.border_color = Color(0.12, 0.10, 0.08, 1.0)
	box.set_border_width_all(2)
	box.set_corner_radius_all(10)
	box.shadow_color = Color(0, 0, 0, 0.28)
	box.shadow_size = 4
	box.shadow_offset = Vector2(0, 3)
	_face.add_theme_stylebox_override("panel", box)
	var ink := Color(0.82, 0.16, 0.18, 1.0) if is_red else Color(0.10, 0.10, 0.12, 1.0)
	for label in [_rank_label, _suit_label, _center_suit]:
		label.add_theme_color_override("font_color", ink)
		label.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.35))
		label.add_theme_constant_override("outline_size", 1)


func _refresh() -> void:
	_back.visible = not face_up
	_face.visible = face_up
	if card == null:
		return
	_style_face(card.is_red())
	_rank_label.text = card.rank_label()
	_suit_label.text = card.suit_symbol()
	_center_suit.text = card.suit_symbol()


func _on_gui_input(event: InputEvent) -> void:
	if not interactive or face_up:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			pressed_slot.emit(slot_index)
			accept_event()
