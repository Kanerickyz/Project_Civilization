class_name LevelCatalog
extends RefCounted
## 每关三轮，以没有奖励加成时的点数和翻牌张数为门槛基准。


const ROUNDS_PER_LEVEL := 3
const GRID_COLUMNS := 3
const GRID_SIZE := GRID_COLUMNS * GRID_COLUMNS

## 前三关门槛不变，此后每关多 12 分（三轮平均每轮多 4 分）。
const TARGETS: PackedInt32Array = [90, 120, 162, 174, 186, 198, 210, 222, 234]


static func level_count() -> int:
	return TARGETS.size()


static func target_for(level_index: int) -> int:
	if level_index < 0 or level_index >= TARGETS.size():
		return TARGETS[TARGETS.size() - 1]
	return int(TARGETS[level_index])


static func is_final_level(level_index: int) -> bool:
	return level_index >= level_count() - 1
