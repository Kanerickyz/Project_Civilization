class_name UiTheme
extends RefCounted
## 竖屏逻辑点 393×852；expand 多出来的空间交给全屏流纹桌布。

const CREAM := Color("#fff2d2")
const GOLD := Color("#ffd15d")
const RED := Color("#ff654a")
const SCORE_BLUE := Color("#70ceff")
const ACTION_BLUE := Color("#0875d5")
const ACTION_RED := Color("#d1362d")
const INK := Color("#281318")
const FONT := preload("res://resources/ui/ui_font.tres")


static func picture(parent: Control, texture: Texture2D, rect: Rect2) -> TextureRect:
	var view := TextureRect.new()
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.texture = texture
	view.position = rect.position
	view.size = rect.size
	view.pivot_offset = rect.size / 2
	parent.add_child(view)
	return view


static func caption(parent: Control, text: String, rect: Rect2, points: int, ink := CREAM) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.position = rect.position
	label.size = rect.size
	label.pivot_offset = rect.size / 2
	var font := FontVariation.new()
	font.base_font = FONT
	font.variation_embolden = 0.65 if points < 21 else 0.85
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", ink)
	label.add_theme_color_override("font_shadow_color", Color("#240d12b0"))
	label.add_theme_constant_override("shadow_offset_y", 2 if points < 24 else 3)
	label.text = text
	parent.add_child(label)
	return label


static func frame(fill: Color, edge: Color, radius: int = 10) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(2)
	box.set_corner_radius_all(radius)
	box.shadow_offset = Vector2(0, 4)
	box.shadow_size = 3 if fill.a == 1.0 else 0
	box.shadow_color = Color("#1c0b10ba")
	return box


static func panel(parent: Control, rect: Rect2, fill := Color("#102333"), edge := GOLD) -> Panel:
	var panel_view := Panel.new()
	panel_view.position = rect.position
	panel_view.size = rect.size
	panel_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel_view.add_theme_stylebox_override("panel", frame(fill, edge))
	parent.add_child(panel_view)
	return panel_view


static func button(parent: Control, text: String, rect: Rect2, fill := ACTION_BLUE) -> Button:
	var action := Button.new()
	action.text = text
	action.position = rect.position
	action.size = rect.size
	action.pivot_offset = rect.size / 2
	action.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var font := FontVariation.new()
	font.base_font = FONT
	font.variation_embolden = 0.8
	action.add_theme_font_override("font", font)
	action.add_theme_font_size_override("font_size", 21)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var tint := fill
		if state == "hover":
			tint = fill.lightened(0.12)
		elif state == "pressed":
			tint = fill.darkened(0.15)
		elif state == "disabled":
			tint = Color("#283b4d")
		var style := frame(tint, tint.lightened(0.45))
		style.border_width_bottom = 5
		style.shadow_color = INK
		style.shadow_size = 2
		style.shadow_offset = Vector2(0, 2)
		action.add_theme_stylebox_override(state, style)
	action.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	action.add_theme_color_override("font_color", Color.WHITE)
	action.add_theme_color_override("font_outline_color", Color("#21111a88"))
	action.add_theme_color_override("font_disabled_color", Color("#bdcdda"))
	action.add_theme_constant_override("outline_size", 3)
	action.button_down.connect(func(): action.scale = Vector2(0.96, 0.96))
	action.button_up.connect(func(): action.scale = Vector2.ONE)
	parent.add_child(action)
	return action
