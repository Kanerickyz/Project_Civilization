class_name UiTheme
extends RefCounted
## 为控件树套用中文可用字体（项目默认 Theme + 递归覆盖）。


const FONT_PATH := "res://resources/ui/ui_font.tres"
const FALLBACK_FONT_PATH := "res://assets/fonts/DroidSansFallbackFull.ttf"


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
