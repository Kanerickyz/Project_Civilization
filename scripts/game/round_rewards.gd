class_name RoundRewards
extends RefCounted
## 整趟的已解锁强化和已领取局间节点；选项随机数独立于洗牌。

enum Kind {
	NONE = -1,
	SORT_RANK = 0,
	SORT_SUIT,
	MARK,
	SPADES,
	HEARTS,
	CLUBS,
	DIAMONDS,
	RAISE_LIMIT,
	EXACT,
	FLUSH,
	PAIR,
	TWO_PAIR,
	STRAIGHT,
	TRIPS,
	ENCHANT,
	TEAR,
	NEIGHBOR_ENCHANT,
}

const LIMIT_BONUS := 5
const OFFER_COUNT := 3
const TITLES := {
	Kind.SORT_RANK: "按大小排序",
	Kind.SORT_SUIT: "按花色排序",
	Kind.MARK: "预览并标记",
	Kind.SPADES: "改成黑桃",
	Kind.HEARTS: "改成红桃",
	Kind.CLUBS: "改成草花",
	Kind.DIAMONDS: "改成方片",
	Kind.RAISE_LIMIT: "爆牌线 +5",
	Kind.EXACT: "恰好满点",
	Kind.FLUSH: "同花",
	Kind.PAIR: "对子",
	Kind.TWO_PAIR: "两对",
	Kind.STRAIGHT: "顺子",
	Kind.TRIPS: "三条",
	Kind.ENCHANT: "减点附魔",
	Kind.TEAR: "永久撕毁一张牌",
	Kind.NEIGHBOR_ENCHANT: "邻位附魔",
}
const CONVERSIONS := {
	Kind.SPADES: PokerCard.Suit.SPADES,
	Kind.HEARTS: PokerCard.Suit.HEARTS,
	Kind.CLUBS: PokerCard.Suit.CLUBS,
	Kind.DIAMONDS: PokerCard.Suit.DIAMONDS,
}
## 十分位整数，按此顺序演示每个满足的已解锁效果。
const MULTIPLIERS := {
	Kind.EXACT: 20,
	Kind.FLUSH: 15,
	Kind.PAIR: 12,
	Kind.TWO_PAIR: 15,
	Kind.STRAIGHT: 18,
	Kind.TRIPS: 20,
}
const CONDITIONS := {
	Kind.EXACT: "爆牌点恰好达到当前爆牌线",
	Kind.FLUSH: "已翻至少两张且全为同一花色",
	Kind.PAIR: "至少有一组恰两张同牌面",
	Kind.TWO_PAIR: "有至少两组恰两张同牌面",
	Kind.STRAIGHT: "有三种或更多连续牌面",
	Kind.TRIPS: "有一组恰三张同牌面",
}

var _unlocked: Array[Kind] = []
var _claimed: Dictionary[int, bool] = {}
var _rng := RandomNumberGenerator.new()


func _init(seed_value: int) -> void:
	_rng.seed = seed_value


func unlocked() -> Array[Kind]:
	return _unlocked.duplicate()


func has(kind: Kind) -> bool:
	return kind in _unlocked


func was_claimed(node: int) -> bool:
	return _claimed.has(node)


func offers_for(node: int, can_enchant := true, can_tear := true, can_neighbor_enchant := true) -> Array[Kind]:
	var pool: Array[Kind] = []
	if was_claimed(node):
		return pool
	for kind: Kind in TITLES:
		if ((kind == Kind.ENCHANT and not can_enchant) or (kind == Kind.TEAR and not can_tear)
				or (kind == Kind.NEIGHBOR_ENCHANT and not can_neighbor_enchant)):
			continue
		if not has(kind):
			pool.append(kind)
	for i in OFFER_COUNT:
		var pick := _rng.randi_range(i, pool.size() - 1)
		var kind := pool[i]
		pool[i] = pool[pick]
		pool[pick] = kind
	return pool.slice(0, OFFER_COUNT)


func claim(node: int, kind: Kind) -> void:
	_claimed[node] = true
	if not needs_card(kind):
		_unlocked.append(kind)


static func needs_card(kind: Kind) -> bool:
	return kind == Kind.MARK or CONVERSIONS.has(kind) or needs_deck_card(kind)


static func needs_deck_card(kind: Kind) -> bool:
	return kind == Kind.ENCHANT or kind == Kind.TEAR or kind == Kind.NEIGHBOR_ENCHANT


static func has_deck_target(kind: Kind, card: PokerCard) -> bool:
	match kind:
		Kind.ENCHANT:
			return not card.enchanted
		Kind.NEIGHBOR_ENCHANT:
			return not card.neighbor_enchanted
		Kind.TEAR:
			return true
	return false


static func title(kind: Kind) -> String:
	var name_text: String = TITLES[kind]
	if MULTIPLIERS.has(kind):
		return "%s ×%s" % [name_text, String.num(float(MULTIPLIERS[kind]) / 10.0, 1)]
	return name_text


static func description(kind: Kind) -> String:
	if MULTIPLIERS.has(kind):
		return "%s，整轮分数乘倍率" % CONDITIONS[kind]
	match kind:
		Kind.SORT_RANK:
			return "翻牌时可将桌上九张按 A 到 K 排列"
		Kind.SORT_SUIT:
			return "翻牌时可按黑桃、红桃、草花、方片排列"
		Kind.MARK:
			return "查看下一手九张，给其中一张牌留下标记"
		Kind.RAISE_LIMIT:
			return "本趟爆牌线从 21 点提高到 26 点"
		Kind.ENCHANT:
			return "从牌库选一张：爆牌点扣除牌点，计分照常"
		Kind.TEAR:
			return "从牌库永久移除一张；本趟至少保留九张"
		Kind.NEIGHBOR_ENCHANT:
			return "从牌库选一张：停牌时上下左右有已翻牌，本张牌分 ×1.2"
		_:
			return "查看下一手九张，选择一张更改花色"
