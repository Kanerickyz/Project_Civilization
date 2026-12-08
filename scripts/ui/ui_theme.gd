class_name UiTheme
extends RefCounted
## 中文字体 + Supercell/CR 式行动色与厚描边面板（见 Documents/Features/SUPERCELL_UIUX.md）。


const FONT_PATH := "res://resources/ui/ui_font.tres"
const FALLBACK_FONT_PATH := "res://assets/fonts/DroidSansFallbackFull.ttf"

## 黄主 / 绿次 / 蓝底 / 红通知
const COLOR_PRIMARY := Color(0.96, 0.78, 0.16, 1.0)
const COLOR_PRIMARY_HOVER := Color(1.0, 0.86, 0.28, 1.0)
const COLOR_PRIMARY_PRESSED := Color(0.82, 0.64, 0.10, 1.0)
const COLOR_SECONDARY := Color(0.32, 0.72, 0.40, 1.0)
const COLOR_SECONDARY_HOVER := Color(0.42, 0.82, 0.50, 1.0)
const COLOR_SECONDARY_PRESSED := Color(0.24, 0.58, 0.32, 1.0)
const COLOR_TERTIARY := Color(0.28, 0.48, 0.78, 1.0)
const COLOR_TERTIARY_HOVER := Color(0.38, 0.58, 0.88, 1.0)
const COLOR_TERTIARY_PRESSED := Color(0.20, 0.36, 0.62, 1.0)
const COLOR_DANGER := Color(0.86, 0.28, 0.26, 1.0)
const COLOR_DANGER_HOVER := Color(0.95, 0.40, 0.36, 1.0)
const COLOR_DANGER_PRESSED := Color(0.70, 0.20, 0.18, 1.0)
const COLOR_PANEL := Color(0.14, 0.26, 0.40, 1.0)
const COLOR_PANEL_SOFT := Color(0.10, 0.16, 0.24, 1.0)
const COLOR_BG := Color(0.08, 0.14, 0.20, 1.0)
const COLOR_OUTLINE := Color(0.06, 0.07, 0.09, 1.0)
const COLOR_TEXT := Color(0.98, 0.97, 0.94, 1.0)
const COLOR_TEXT_MUTED := Color(0.78, 0.84, 0.90, 1.0)

const BORDER_THICK := 3
const BORDER_THIN := 2
const CORNER := 10


enum Role {
	PRIMARY,
	SECONDARY,
	TERTIARY,
	DANGER,
	NEUTRAL,
}


static func load_font() -> Font:
	var font: Font = load(FONT_PATH) as Font
	if font == null:
		font = load(FALLBACK_FONT_PATH) as Font
	return font


static func apply(root: Control) -> void:
	var font := load_font()
	if font == null:
		return
	_apply_to_control(root, font)
	_apply_recursive(root, font)


static func apply_to_node(node: Control) -> void:
	var font := load_font()
	if font == null:
		return
	_apply_to_control(node, font)


static func style_button(button: Button, role: Role, min_height: float = 44.0) -> void:
	apply_to_node(button)
	button.custom_minimum_size.y = maxf(button.custom_minimum_size.y, min_height)
	button.add_theme_font_size_override("font_size", 15 if role == Role.PRIMARY else 13)
	button.add_theme_color_override("font_color", COLOR_TEXT)
	button.add_theme_color_override("font_hover_color", COLOR_TEXT)
	button.add_theme_color_override("font_pressed_color", COLOR_TEXT)
	button.add_theme_color_override("font_disabled_color", Color(0.75, 0.78, 0.82, 0.65))
	button.add_theme_color_override("font_outline_color", COLOR_OUTLINE)
	button.add_theme_constant_override("outline_size", 2)
	var colors := _role_colors(role)
	button.add_theme_stylebox_override("normal", _make_box(colors["normal"], BORDER_THICK))
	button.add_theme_stylebox_override("hover", _make_box(colors["hover"], BORDER_THICK))
	button.add_theme_stylebox_override("pressed", _make_box(colors["pressed"], BORDER_THICK))
	button.add_theme_stylebox_override("disabled", _make_box(colors["disabled"], BORDER_THIN))
	button.add_theme_stylebox_override("focus", _make_box(colors["hover"], BORDER_THICK))


static func style_panel(panel: Panel) -> void:
	apply_to_node(panel)
	panel.add_theme_stylebox_override("panel", _make_box(COLOR_PANEL, BORDER_THICK))


static func style_label(label: Label, muted: bool = false) -> void:
	apply_to_node(label)
	label.add_theme_color_override("font_color", COLOR_TEXT_MUTED if muted else COLOR_TEXT)
	label.add_theme_color_override("font_outline_color", COLOR_OUTLINE)
	label.add_theme_constant_override("outline_size", 2 if not muted else 1)


static func style_background(rect: ColorRect, soft: bool = false) -> void:
	rect.color = COLOR_PANEL_SOFT if soft else COLOR_BG


static func _role_colors(role: Role) -> Dictionary:
	match role:
		Role.PRIMARY:
			return {
				"normal": COLOR_PRIMARY,
				"hover": COLOR_PRIMARY_HOVER,
				"pressed": COLOR_PRIMARY_PRESSED,
				"disabled": Color(0.45, 0.40, 0.22, 0.7),
			}
		Role.SECONDARY:
			return {
				"normal": COLOR_SECONDARY,
				"hover": COLOR_SECONDARY_HOVER,
				"pressed": COLOR_SECONDARY_PRESSED,
				"disabled": Color(0.28, 0.40, 0.30, 0.7),
			}
		Role.DANGER:
			return {
				"normal": COLOR_DANGER,
				"hover": COLOR_DANGER_HOVER,
				"pressed": COLOR_DANGER_PRESSED,
				"disabled": Color(0.42, 0.24, 0.24, 0.7),
			}
		Role.NEUTRAL:
			return {
				"normal": Color(0.22, 0.28, 0.34, 1.0),
				"hover": Color(0.30, 0.36, 0.42, 1.0),
				"pressed": Color(0.16, 0.20, 0.26, 1.0),
				"disabled": Color(0.18, 0.20, 0.24, 0.7),
			}
		_:
			return {
				"normal": COLOR_TERTIARY,
				"hover": COLOR_TERTIARY_HOVER,
				"pressed": COLOR_TERTIARY_PRESSED,
				"disabled": Color(0.24, 0.30, 0.42, 0.7),
			}


static func _make_box(fill: Color, border_w: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = COLOR_OUTLINE
	box.set_border_width_all(border_w)
	box.set_corner_radius_all(CORNER)
	box.content_margin_left = 10
	box.content_margin_right = 10
	box.content_margin_top = 8
	box.content_margin_bottom = 8
	box.shadow_color = Color(0, 0, 0, 0.35)
	box.shadow_size = 2
	box.shadow_offset = Vector2(0, 2)
	return box


static func _apply_to_control(control: Control, font: Font) -> void:
	control.add_theme_font_override("font", font)
	if control is RichTextLabel:
		control.add_theme_font_override("normal_font", font)
		control.add_theme_font_override("bold_font", font)
		control.add_theme_font_override("italics_font", font)
		control.add_theme_font_override("bold_italics_font", font)
		control.add_theme_font_override("mono_font", font)


static func _apply_recursive(node: Node, font: Font) -> void:
	for child in node.get_children():
		if child is Control:
			_apply_to_control(child as Control, font)
		_apply_recursive(child, font)
