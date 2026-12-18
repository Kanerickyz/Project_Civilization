extends Node
## 闯关会话：主菜单直进关卡 1；通关进下一关；三关全通回菜单。


const MENU_SCENE := "res://scenes/main/main_menu.tscn"
const MATCH_SCENE := "res://scenes/main/match.tscn"

var level_index: int = 0
var run_seed: int = 0
var active: bool = false
var run_cleared: bool = false
var chips: ChipRack
var deck: PokerDeck


func begin_run(p_seed: int = -1) -> void:
	if p_seed < 0:
		run_seed = int(Time.get_unix_time_from_system()) ^ int(randi())
	else:
		run_seed = p_seed
	chips = ChipRack.new(run_seed)
	deck = PokerDeck.new()
	level_index = 0
	active = true
	run_cleared = false


func clear_run() -> void:
	chips = null
	deck = null
	active = false
	run_cleared = false
	level_index = 0


func has_active_run() -> bool:
	return active


func current_target() -> int:
	return LevelCatalog.target_for(level_index)


func advance_after_win() -> bool:
	if not active:
		return false
	if LevelCatalog.is_final_level(level_index):
		run_cleared = true
		active = false
		return false
	if not chips.leave_shop(level_index):
		return false
	level_index += 1
	return true


func retry_level(game: FlipMatch) -> bool:
	if not active or game.level_index != level_index or game.chips != chips or game.deck != deck:
		return false
	return game.claim_retry()
