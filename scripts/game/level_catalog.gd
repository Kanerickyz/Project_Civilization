class_name LevelCatalog
extends RefCounted
## 示意三关目标：贴近 21×3=63 量级，递增加压。


const LEVEL_COUNT := 3
const ROUNDS_PER_LEVEL := 3
const GRID_SIZE := 9

## 关卡目标分（三轮得分之和）。
const TARGETS: PackedInt32Array = [40, 50, 58]


static func target_for(level_index: int) -> int:
	if level_index < 0 or level_index >= TARGETS.size():
		return TARGETS[TARGETS.size() - 1]
	return int(TARGETS[level_index])


static func level_title(level_index: int) -> String:
	return "关卡 %d" % (level_index + 1)


static func is_final_level(level_index: int) -> bool:
	return level_index >= LEVEL_COUNT - 1
