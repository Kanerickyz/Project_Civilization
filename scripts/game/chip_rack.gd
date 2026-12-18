class_name ChipRack
extends RefCounted
## 一次闯关共享这盘筹码；空位保留，投哪枚就消耗哪枚。

enum Kind { EMPTY, GOLD }
enum Effect { NONE, REDEAL_ROUND }

const CAPACITY := 3
const EFFECTS := {Kind.EMPTY: Effect.NONE, Kind.GOLD: Effect.REDEAL_ROUND}
const TITLES := {Kind.EMPTY: "", Kind.GOLD: "免死金牌"}

var _slots: Array[Kind] = []


func _init() -> void:
	_slots.resize(CAPACITY)
	_slots.fill(Kind.GOLD)


func kind_at(index: int) -> Kind:
	return _slots[index] if index >= 0 and index < _slots.size() else Kind.EMPTY


func remaining(effect: Effect) -> int:
	var count := 0
	for kind in _slots:
		if EFFECTS[kind] == effect:
			count += 1
	return count


func spend(index: int, effect: Effect) -> bool:
	if effect == Effect.NONE or EFFECTS[kind_at(index)] != effect:
		return false
	_slots[index] = Kind.EMPTY
	return true
