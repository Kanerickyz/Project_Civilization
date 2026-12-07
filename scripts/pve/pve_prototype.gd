extends Control
## 最小可玩 PvE 据点原型 UI：经营 → 部署 → 自动战。

const MAIN_MENU_SCENE_PATH := "res://scenes/main/main_menu.tscn"
const BOARD_CONFIG_PATH := "res://resources/map/board_config.tres"
const UiThemeScript := preload("res://scripts/ui/ui_theme.gd")
const GridBoardViewScript := preload("res://scripts/map/grid_board_view.gd")
const BoardConfigScript := preload("res://scripts/map/board_config.gd")
const PveMatchScript := preload("res://scripts/pve/pve_match.gd")

var _match: PveMatch
var _board_config: BoardConfig
var _board_view: GridBoardView
var _title: Label
var _hint: Label
var _log: Label
var _buy_button: Button
var _deploy_button: Button
var _battle_button: Button
var _back_button: Button
var _result_panel: PanelContainer
var _result_label: Label
var _battle_running: bool = false
var _bottom_bar: MarginContainer


func _ready() -> void:
	UiThemeScript.apply(self)
	_board_config = _load_board_config()
	_match = PveMatchScript.new()
	_match.setup(_board_config.grid_width, _board_config.grid_height)
	_match.board.changed.connect(_refresh_board_view)
	_build()
	_enter_economy_ui()
	_refresh_all()


func _load_board_config() -> BoardConfig:
	var cfg := load(BOARD_CONFIG_PATH) as BoardConfig
	if cfg != null:
		return cfg
	return BoardConfigScript.new()


func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.color = Color("121820")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	_board_view = GridBoardViewScript.new()
	_board_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_board_view.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_board_view)
	_board_view.setup(_board_config)
	_board_view.set_terrain_cells(_match.board.terrain_cells())
	_board_view.cell_clicked.connect(_on_cell_clicked)

	var top := MarginContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.add_theme_constant_override("margin_left", 10)
	top.add_theme_constant_override("margin_top", 8)
	top.add_theme_constant_override("margin_right", 10)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)

	var top_col := VBoxContainer.new()
	top_col.add_theme_constant_override("separation", 4)
	top_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(top_col)

	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 16)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_col.add_child(_title)

	_hint = Label.new()
	_hint.add_theme_font_size_override("font_size", 13)
	_hint.add_theme_color_override("font_color", Color("c5d0dc"))
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_col.add_child(_hint)

	_log = Label.new()
	_log.add_theme_font_size_override("font_size", 12)
	_log.add_theme_color_override("font_color", Color("9eb6c8"))
	_log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_col.add_child(_log)

	_bottom_bar = MarginContainer.new()
	_bottom_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_bottom_bar.add_theme_constant_override("margin_left", 10)
	_bottom_bar.add_theme_constant_override("margin_right", 10)
	_bottom_bar.add_theme_constant_override("margin_bottom", 12)
	add_child(_bottom_bar)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_bottom_bar.add_child(row)

	_buy_button = Button.new()
	_buy_button.text = "买斧兵"
	_buy_button.pressed.connect(_on_buy_pressed)
	row.add_child(_buy_button)

	_deploy_button = Button.new()
	_deploy_button.text = "进入部署"
	_deploy_button.pressed.connect(_on_deploy_pressed)
	row.add_child(_deploy_button)

	_battle_button = Button.new()
	_battle_button.text = "开始自动战"
	_battle_button.pressed.connect(_on_battle_pressed)
	row.add_child(_battle_button)

	_back_button = Button.new()
	_back_button.text = "返回"
	_back_button.pressed.connect(_on_back_pressed)
	row.add_child(_back_button)

	_result_panel = PanelContainer.new()
	_result_panel.visible = false
	_result_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_result_panel.custom_minimum_size = Vector2(260, 120)
	add_child(_result_panel)
	var result_box := VBoxContainer.new()
	result_box.add_theme_constant_override("separation", 12)
	_result_panel.add_child(result_box)
	_result_label = Label.new()
	_result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result_box.add_child(_result_label)
	var menu_btn := Button.new()
	menu_btn.text = "返回主菜单"
	menu_btn.pressed.connect(_on_back_pressed)
	result_box.add_child(menu_btn)


func _enter_economy_ui() -> void:
	_battle_running = false
	_apply_deploy_overlay(false)


func _apply_deploy_overlay(enabled: bool) -> void:
	if _board_view == null or _match == null:
		return
	var cells: Array = _match.board.player_deploy_cells() if enabled else []
	_board_view.set_deploy_mode(enabled, cells)


func _refresh_all() -> void:
	if _match == null:
		return
	_title.text = "PvE 原型 · %s" % _match.status_text()
	_hint.text = _match.economy_hint()
	_log.text = _match.log_line
	_buy_button.visible = _match.phase == PveMatch.Phase.ECONOMY
	_buy_button.disabled = not _match.can_buy_soldier()
	_deploy_button.visible = _match.phase == PveMatch.Phase.ECONOMY
	_battle_button.visible = _match.phase == PveMatch.Phase.DEPLOY
	_battle_button.disabled = not _match.bench.is_empty() or _match.living_players().is_empty()
	_apply_deploy_overlay(_match.phase == PveMatch.Phase.DEPLOY)
	if _match.phase == PveMatch.Phase.RESULT:
		_result_panel.visible = true
		_result_label.text = _match.status_text()
		_buy_button.visible = false
		_deploy_button.visible = false
		_battle_button.visible = false
	_refresh_board_view()


func _refresh_board_view() -> void:
	if _board_view == null or _match == null:
		return
	var move_cells: Array = []
	if _match.phase == PveMatch.Phase.DEPLOY:
		move_cells = _match.board.player_deploy_cells()
	_board_view.sync_tactical_units(
		_match.board.living_units(),
		Vector2i(-1, -1),
		move_cells,
		[]
	)


func _on_cell_clicked(cell: Vector2i) -> void:
	if _match.phase != PveMatch.Phase.DEPLOY:
		return
	_match.try_deploy_at(cell)
	_refresh_all()


func _on_buy_pressed() -> void:
	_match.buy_soldier()
	_refresh_all()


func _on_deploy_pressed() -> void:
	if _match.begin_deploy():
		_refresh_all()
	else:
		_refresh_all()


func _on_battle_pressed() -> void:
	if _battle_running:
		return
	if not _match.begin_battle():
		_refresh_all()
		return
	_refresh_all()
	_run_battle()


func _run_battle() -> void:
	_battle_running = true
	_buy_button.visible = false
	_deploy_button.visible = false
	_battle_button.visible = false
	while _match.phase == PveMatch.Phase.BATTLE:
		var cont := _match.advance_battle_tick()
		_refresh_all()
		await get_tree().create_timer(0.35).timeout
		if not cont:
			break
	_battle_running = false
	_refresh_all()


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file(MAIN_MENU_SCENE_PATH)
