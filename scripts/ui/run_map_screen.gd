extends Control
## 兼容入口：玩家路径已无选关。有进行中的 run 则直进下一关；否则回主菜单。


@onready var _title_label: Label = %TitleLabel
@onready var _status_label: Label = %StatusLabel
@onready var _resource_label: Label = %ResourceLabel
@onready var _graph_scroll: ScrollContainer = %GraphScroll
@onready var _graph_box: Control = %GraphBox
@onready var _btn_restart: Button = %RestartButton
@onready var _btn_menu: Button = %MenuButton
@onready var _background: ColorRect = $Background


func _ready() -> void:
	UiTheme.apply(self)
	UiTheme.style_background(_background)
	UiTheme.style_label(_title_label)
	UiTheme.style_label(_resource_label, true)
	UiTheme.style_label(_status_label, true)
	UiTheme.style_button(_btn_restart, UiTheme.Role.PRIMARY, 48.0)
	UiTheme.style_button(_btn_menu, UiTheme.Role.DANGER, 48.0)
	_graph_scroll.visible = false
	_graph_box.visible = false
	_btn_restart.pressed.connect(_on_restart_pressed)
	_btn_menu.pressed.connect(_on_menu_pressed)
	_title_label.text = "%s远征" % RunState.CIVILIZATION_NAME
	_resource_label.text = ""
	## 进行中：跳过列表，直进下一关。
	if RunSession.is_ongoing() and RunSession.enter_next_battle():
		_status_label.text = "进入下一关…"
		call_deferred("_go_match")
		return
	## 通关/失败：仅保留重开与回菜单，不展示选关。
	if RunSession.has_active_run():
		var run := RunSession.active
		_status_label.text = run.status_text if not run.status_text.is_empty() else (
			"远征胜利" if run.outcome == RunState.Outcome.WON else "远征失败"
		)
		_btn_restart.visible = true
		return
	_status_label.text = "无进行中的远征"
	_btn_restart.visible = true


func _go_match() -> void:
	get_tree().change_scene_to_file(RunSession.MATCH_SCENE)


func _on_restart_pressed() -> void:
	RunSession.begin_run()
	if RunSession.enter_first_battle():
		get_tree().change_scene_to_file(RunSession.MATCH_SCENE)
	else:
		get_tree().change_scene_to_file(RunSession.MENU_SCENE)


func _on_menu_pressed() -> void:
	RunSession.clear_run()
	get_tree().change_scene_to_file(RunSession.MENU_SCENE)
