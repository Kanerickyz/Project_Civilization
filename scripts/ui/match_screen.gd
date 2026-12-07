extends Control
## 绿场最小可玩：经营/部署/自动战 HUD。


@onready var _board: FlatBoardView = %FlatBoardView
@onready var _phase_label: Label = %PhaseLabel
@onready var _gold_icon: TextureRect = %GoldIcon
@onready var _gold_label: Label = %GoldLabel
@onready var _wood_icon: TextureRect = %WoodIcon
@onready var _wood_label: Label = %WoodLabel
@onready var _pop_label: Label = %PopLabel
@onready var _hint_label: Label = %HintLabel
@onready var _result_label: Label = %ResultLabel
@onready var _btn_spear: Button = %BuySpearman
@onready var _btn_mine: Button = %BuyGoldMine
@onready var _btn_tower: Button = %BuyTower
@onready var _btn_deploy: Button = %ToDeploy
@onready var _btn_battle: Button = %StartBattle
@onready var _btn_next: Button = %NextRound
@onready var _btn_restart: Button = %Restart
@onready var _btn_menu: Button = %BackMenu

var _match: MatchController


func _ready() -> void:
	UiTheme.apply(self)
	_match = MatchController.new()
	_match.name = "MatchController"
	add_child(_match)
	_apply_icons()
	_board.cell_pressed.connect(_on_cell_pressed)
	_match.state_changed.connect(_refresh)
	_match.battle_tick_advanced.connect(_refresh)
	_btn_spear.pressed.connect(func() -> void: _match.select_build(EntityDef.Kind.SPEARMAN))
	_btn_mine.pressed.connect(func() -> void: _match.select_build(EntityDef.Kind.GOLD_MINE))
	_btn_tower.pressed.connect(func() -> void: _match.select_build(EntityDef.Kind.ARROW_TOWER))
	_btn_deploy.pressed.connect(_match.begin_deploy_from_economy)
	_btn_battle.pressed.connect(_match.start_battle)
	_btn_next.pressed.connect(_match.continue_after_battle)
	_btn_restart.pressed.connect(_match.restart_match)
	_btn_menu.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn"))
	_refresh()


func _apply_icons() -> void:
	_gold_icon.texture = IconCatalog.texture(IconCatalog.GOLD)
	_wood_icon.texture = IconCatalog.texture(IconCatalog.WOOD)
	_set_button_icon(_btn_spear, EntityDef.Kind.SPEARMAN)
	_set_button_icon(_btn_mine, EntityDef.Kind.GOLD_MINE)
	_set_button_icon(_btn_tower, EntityDef.Kind.ARROW_TOWER)


func _set_button_icon(button: Button, kind: EntityDef.Kind) -> void:
	var tex := IconCatalog.texture_for_kind(kind)
	if tex == null:
		return
	button.icon = tex
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 28)


func _refresh() -> void:
	_board.set_match_state(_match.state)
	var st := _match.state
	_phase_label.text = "第 %d 回合 · %s" % [st.round_index, _match.phase_label()]
	_gold_label.text = str(st.gold)
	_wood_label.text = str(st.wood)
	_pop_label.text = "人口 %d/%d" % [st.population, MatchState.POPULATION_CAP]
	var selected := _match.def_for_kind(_match.selected_kind)
	_hint_label.text = "选中：%s（金%d 木%d）· 点己方半场空格放置" % [
		selected.display_name, selected.gold_cost, selected.wood_cost
	]
	if st.phase == MatchState.Phase.BATTLE:
		_hint_label.text = "自动战 · 连续移动 %.1fs / %.0fs · 据点波次出兵" % [
			st.battle_time, MatchState.BATTLE_TIME_LIMIT
		]
	_result_label.text = st.result_text
	_btn_spear.disabled = st.phase != MatchState.Phase.ECONOMY and st.phase != MatchState.Phase.DEPLOY
	_btn_mine.disabled = _btn_spear.disabled
	_btn_tower.disabled = _btn_spear.disabled
	_btn_deploy.disabled = st.phase != MatchState.Phase.ECONOMY
	_btn_battle.disabled = st.phase != MatchState.Phase.DEPLOY and st.phase != MatchState.Phase.ECONOMY
	var can_continue := (
		st.phase == MatchState.Phase.RESULT
		and st.result_text.begins_with("本回合结束")
	)
	_btn_next.disabled = not can_continue
	_btn_restart.visible = st.phase == MatchState.Phase.RESULT


func _on_cell_pressed(cell: Vector2i) -> void:
	_match.try_place_at(cell)
