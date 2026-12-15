extends Control

const MATCH_SCENE_PATH := "res://scenes/main/match.tscn"

@onready var _start_button: Button = %StartButton
@onready var _exit_button: Button = %ExitButton
@onready var _version_label: Label = %VersionLabel
@onready var _title: Label = %Title
@onready var _subtitle: Label = %Subtitle
@onready var _blurb: Label = %Blurb
@onready var _background: ColorRect = $Background


func _ready() -> void:
	UiTheme.apply(self)
	UiTheme.style_background(_background)
	UiTheme.style_label(_title)
	UiTheme.style_label(_subtitle, true)
	UiTheme.style_label(_blurb, true)
	UiTheme.style_label(_version_label, true)
	UiTheme.style_button(_start_button, UiTheme.Role.PRIMARY, 52.0)
	UiTheme.style_button(_exit_button, UiTheme.Role.DANGER, 44.0)
	_start_button.text = "开始征战"
	_subtitle.text = "招兵杀敌 · 连续刷怪 · 军队构筑"
	_blurb.text = "击杀掉金再招兵 · 守住主城撑住一局长图"
	_start_button.pressed.connect(_on_start_pressed)
	_exit_button.pressed.connect(_on_exit_pressed)
	_refresh_version_label()
	if OS.has_feature("web"):
		_exit_button.visible = false
	_start_button.grab_focus()


func _refresh_version_label() -> void:
	var version := str(ProjectSettings.get_setting("application/config/version", "0.0.0"))
	if version.is_empty():
		version = "0.0.0"
	_version_label.text = "v%s" % version


func _on_start_pressed() -> void:
	RunSession.begin_survivor()
	get_tree().change_scene_to_file(MATCH_SCENE_PATH)


func _on_exit_pressed() -> void:
	if OS.has_feature("web"):
		return
	get_tree().quit()
