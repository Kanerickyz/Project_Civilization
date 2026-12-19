class_name ChipRack
extends RefCounted
## 一趟闯关共享的未押筹码。桌面押注由 FlipMatch 单独管理。

enum Kind {
	COMMON, SPADES, HEARTS, DIAMONDS, CLUBS,
	TO_SPADES, TO_HEARTS, TO_DIAMONDS, TO_CLUBS,
	PAIR, ALL_SPADES, ALL_HEARTS, ALL_DIAMONDS, ALL_CLUBS,
}

const STARTING_CHIPS := 10
const LEVEL_REWARD := 2
const PRICE := 2
const OFFER_COUNT := 3
const FREE_REFRESHES := 2
const RESCUE_LIMIT := 3
const SUIT_KINDS := [Kind.SPADES, Kind.HEARTS, Kind.DIAMONDS, Kind.CLUBS]
const CONVERSIONS := [Kind.TO_SPADES, Kind.TO_HEARTS, Kind.TO_DIAMONDS, Kind.TO_CLUBS]
const SINGLE_SUITS := [Kind.ALL_SPADES, Kind.ALL_HEARTS, Kind.ALL_DIAMONDS, Kind.ALL_CLUBS]
const TITLES := [
	"通用", "黑桃", "红桃", "方块", "梅花",
	"转黑桃", "转红桃", "转方块", "转梅花",
	"对子", "全黑桃", "全红桃", "全方块", "全梅花",
]

var rescues_left := RESCUE_LIMIT
var offers: Array[int] = []
var refreshes_left := 0
var _rng := RandomNumberGenerator.new()
var _counts: Array[int] = []
var _rewarded: Array[int] = []
var _shop_level := -1


func _init(seed_value: int = -1) -> void:
	if seed_value >= 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()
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
	if _shop_level >= 0:
		refreshes_left = FREE_REFRESHES
		_draw_offers()
	return true


func _draw_offers() -> void:
	var pool := range(Kind.SPADES, Kind.size())
	offers.clear()
	for i in OFFER_COUNT:
		offers.append(pool.pop_at(_rng.randi_range(0, pool.size() - 1)))


func refresh_shop() -> bool:
	if _shop_level < 0 or refreshes_left <= 0:
		return false
	refreshes_left -= 1
	_draw_offers()
	return true


func can_buy(kind: int) -> bool:
	return _shop_level >= 0 and kind in offers and count(Kind.COMMON) >= PRICE


func buy(kind: int) -> bool:
	if not can_buy(kind):
		return false
	_counts[Kind.COMMON] -= PRICE
	_counts[kind] += 1
	return true


func leave_shop(level: int) -> bool:
	if _shop_level < 0 or level != _shop_level:
		return false
	_shop_level = -1
	offers.clear()
	refreshes_left = 0
	return true
