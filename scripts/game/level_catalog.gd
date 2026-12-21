class_name LevelCatalog
extends RefCounted
## 每关三轮，以没有奖励加成时的点数和翻牌张数为门槛基准。


const LEVEL_COUNT := 3
const ROUNDS_PER_LEVEL := 3
const GRID_SIZE := 9

## 各关基准：15 点 × 2 张、20 点 × 2 张、18 点 × 3 张，各三轮。
const TARGETS: PackedInt32Array = [90, 120, 162]


static func target_for(level_index: int) -> int:
	if level_index < 0 or level_index >= TARGETS.size():
		return TARGETS[TARGETS.size() - 1]
	return int(TARGETS[level_index])


static func level_title(level_index: int) -> String:
	return "关卡 %d" % (level_index + 1)


static func is_final_level(level_index: int) -> bool:
	return level_index >= LEVEL_COUNT - 1
