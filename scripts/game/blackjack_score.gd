class_name BlackjackScore
extends RefCounted
## 一次翻牌的计分明细。点数、停牌预览和逐枚结算共用同一份结果。

class ChipStep:
	var kind: int
	var multiplier: int
	var bonus: int
	var subtotal: int

var points := 0
var value := 0
var steps: Array[ChipStep] = []


static func total_from_cards(cards: Array) -> int:
	var ranks: Array[int] = []
	for item in cards:
		var card := item as PokerCard
		if card == null:
			continue
		ranks.append(card.rank)
	return total_from_ranks(ranks)


static func total_from_ranks(ranks: Array[int]) -> int:
	var total := 0
	var aces := 0
	for rank in ranks:
		if rank == 1:
			aces += 1
			total += 1
		elif rank >= 10:
			total += 10
		else:
			total += clampi(rank, 2, 9)
	for _i in aces:
		if total + 10 <= 21:
			total += 10
		else:
			break
	return total


static func is_bust(total: int) -> bool:
	return total > 21


static func score(cards: Array[PokerCard], stakes: Array[int]) -> int:
	return evaluate(cards, stakes).value


static func evaluate(cards: Array[PokerCard], stakes: Array[int]) -> BlackjackScore:
	var result := BlackjackScore.new()
	if cards.is_empty():
		return result
	result.points = total_from_cards(cards)
	var bust := is_bust(result.points)
	result.value = 0 if bust else result.points
	var by_kind: Dictionary[int, int] = {ChipRack.Kind.COMMON: 1}
	var hard_total := 0
	var soft_kind := -1
	for card in cards:
		var kind: int = ChipRack.SUIT_KINDS[card.suit]
		hard_total += card.hard_points()
		by_kind[kind] = by_kind.get(kind, 0) + card.hard_points()
		# 原始点数不变时，让押注倍率最高的 A 取 11。
		if card.rank == 1 and (soft_kind < 0 or stakes.count(kind) > stakes.count(soft_kind)):
			soft_kind = kind
	if soft_kind >= 0:
		by_kind[soft_kind] += result.points - hard_total

	# 每次翻倍只加该花色当前的小计，不翻倍通用奖励或其他花色。
	var multipliers: Dictionary[int, int] = {}
	for kind in stakes:
		var step := ChipStep.new()
		step.kind = kind
		if kind != ChipRack.Kind.COMMON:
			multipliers[kind] = multipliers.get(kind, 1) * 2
		step.multiplier = multipliers.get(kind, 1)
		step.bonus = 0 if bust else by_kind.get(kind, 0)
		if kind != ChipRack.Kind.COMMON:
			by_kind[kind] = step.bonus * 2
		result.value += step.bonus
		step.subtotal = result.value
		result.steps.append(step)
	return result
