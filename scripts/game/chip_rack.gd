class_name ChipRack
extends RefCounted
## 一趟闯关共享的未押筹码。桌面押注由 FlipMatch 单独管理。

enum Kind { COMMON, SPADES, HEARTS, DIAMONDS, CLUBS }

const STARTING_CHIPS := 3
const LEVEL_REWARD := 2
const SUIT_PRICE := 2
const RESCUE_LIMIT := 3
const SUIT_KINDS := [Kind.SPADES, Kind.HEARTS, Kind.DIAMONDS, Kind.CLUBS]
const TITLES := ["通用", "黑桃", "红桃", "方块", "梅花"]

var rescues_left := RESCUE_LIMIT
var _counts: Array[int] = []
var _rewarded: Array[int] = []
var _shop_level := -1


func _init() -> void:
	_counts.resize(Kind.size())
	_counts.fill(0)
	_counts[Kind.COMMON] = STARTING_CHIPS


func count(kind: int) -> int:
	return _counts[kind] if kind >= 0 and kind < _counts.size() else 0


func take(kind: int) -> bool:
	if count(kind) < 1:
		return false
	_counts[kind] -= 1
	return true


func return_chip(kind: int) -> void:
	_counts[kind] += 1


func can_rescue() -> bool:
	return rescues_left > 0 and count(Kind.COMMON) > 0


func spend_rescue() -> bool:
	if not can_rescue():
		return false
	take(Kind.COMMON)
	rescues_left -= 1
	return true


func reward_win(level: int) -> bool:
	if level < 0 or level >= LevelCatalog.LEVEL_COUNT or level in _rewarded:
		return false
	_rewarded.append(level)
	_counts[Kind.COMMON] += LEVEL_REWARD
	_shop_level = -1 if LevelCatalog.is_final_level(level) else level
	return true


func can_buy(kind: int) -> bool:
	return _shop_level >= 0 and kind in SUIT_KINDS and count(Kind.COMMON) >= SUIT_PRICE


func buy(kind: int) -> bool:
	if not can_buy(kind):
		return false
	_counts[Kind.COMMON] -= SUIT_PRICE
	_counts[kind] += 1
	return true


func leave_shop(level: int) -> bool:
	if _shop_level < 0 or level != _shop_level:
		return false
	_shop_level = -1
	return true
