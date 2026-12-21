extends Node
## 整趟在同一个牌局模型内推进，回主菜单后重开才创建新的牌组与奖励状态。


const MENU_SCENE := "res://scenes/main/main_menu.tscn"
const MATCH_SCENE := "res://scenes/main/match.tscn"

var game: FlipMatch


func begin_run(seed_value: int = -1) -> void:
	if seed_value < 0:
		seed_value = int(Time.get_unix_time_from_system()) ^ int(randi())
	game = FlipMatch.new(seed_value)


func clear_run() -> void:
	game = null
