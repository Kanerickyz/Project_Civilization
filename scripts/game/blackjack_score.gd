class_name BlackjackScore
extends RefCounted
## 一次翻牌的计分明细。停牌后才由界面按阶段揭示。

const BUST_LIMIT := 21

class ChipStep:
	var kind: int
	var multiplier: int
	var bonus: int
	var subtotal: int

var points := 0
var card_count := 0
var card_points: Array[int] = []
var face_score := 0
var scaled_score := 0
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
		if not is_bust(total + 10):
			total += 10
		else:
			break
	return total


static func is_bust(total: int) -> bool:
	return total > BUST_LIMIT


static func score(cards: Array[PokerCard], stakes: Array[int]) -> int:
	return evaluate(cards, stakes).value


static func evaluate(cards: Array[PokerCard], stakes: Array[int]) -> BlackjackScore:
	var result := BlackjackScore.new()
	if cards.is_empty():
		return result
	result.points = total_from_cards(cards)
	result.card_count = cards.size()
	var bust := is_bust(result.points)
	result.face_score = 0 if bust else result.points
	var by_kind: Dictionary[int, int] = {}
	var hard_total := 0
	var soft_index := -1
	var best_aces := -1
	for card in cards:
		var kind: int = ChipRack.SUIT_KINDS[card.suit]
		hard_total += card.hard_points()
		by_kind[kind] = by_kind.get(kind, 0) + card.hard_points()
		# 原始点数不变时，让押注倍率最高的 A 取 11。
		if card.rank == 1 and stakes.count(kind) > best_aces:
			soft_index = result.card_points.size()
			best_aces = stakes.count(kind)
		result.card_points.append(card.hard_points())
	if soft_index >= 0 and result.points > hard_total:
		result.card_points[soft_index] += 10
		by_kind[ChipRack.SUIT_KINDS[cards[soft_index].suit]] += 10
	# 软 A 分配后、花色加成前判断对子。J/Q/K 和 10 都算 10。
	var has_pair := false
	for p in result.card_points:
		if result.card_points.count(p) >= 2:
			has_pair = true
			break
	var single_suit := by_kind.size() == 1

	# 保留桌上位置。先花色，再张数、通用，最后才应用整轮倍率。
	var multipliers: Dictionary[int, int] = {}
	for kind in stakes:
		var step := ChipStep.new()
		step.kind = kind
		result.steps.append(step)
		if kind not in ChipRack.SUIT_KINDS:
			continue
		multipliers[kind] = multipliers.get(kind, 1) * 2
		step.multiplier = multipliers[kind]
		step.bonus = 0 if bust else by_kind.get(kind, 0)
		by_kind[kind] = step.bonus * 2
		result.face_score += step.bonus
		step.subtotal = result.face_score

	result.scaled_score = result.face_score * result.card_count
	result.value = result.scaled_score
	for step in result.steps:
		if step.kind == ChipRack.Kind.COMMON:
			step.bonus = 0 if bust else 1
			result.value += step.bonus
			step.subtotal = result.value
	for step in result.steps:
		var matched := false
		if step.kind == ChipRack.Kind.PAIR:
			matched = has_pair
		elif step.kind in ChipRack.SINGLE_SUITS:
			matched = single_suit and step.kind == ChipRack.SINGLE_SUITS[cards[0].suit]
		else:
			continue
		step.multiplier = 2 if matched and not bust else 1
		step.bonus = result.value if step.multiplier == 2 else 0
		result.value += step.bonus
		step.subtotal = result.value
	return result
