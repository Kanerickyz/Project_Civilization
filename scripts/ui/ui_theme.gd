class_name UiTheme
extends RefCounted
## 为控件树套用中文可用字体。


const FONT_PATH := "res://resources/ui/ui_font.tres"


static func apply(root: Control) -> void:
	var font: Font = load(FONT_PATH) as Font
	if font == null:
		font = load("res://assets/fonts/DroidSansFallbackFull.ttf") as Font
	if font == null:
		return
	root.add_theme_font_override("font", font)
	_apply_recursive(root, font)


static func _apply_recursive(node: Node, font: Font) -> void:
	for child in node.get_children():
		if child is Control:
			var control := child as Control
			control.add_theme_font_override("font", font)
			if control is Label or control is Button or control is LineEdit or control is RichTextLabel:
				pass
		_apply_recursive(child, font)
