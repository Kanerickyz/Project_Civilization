class_name BlackjackScore
extends RefCounted
## 软 A：不爆时按 11，否则按 1。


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


## 先定原始软点，再算花色额外得分。至多一个 A 可取 11，优先分给命中的 A。
static func score(cards: Array[PokerCard], stakes: Array[int]) -> int:
	var total := total_from_cards(cards)
	if cards.is_empty() or is_bust(total):
		return 0
	var bonus := stakes.count(ChipRack.Kind.COMMON)
	var hard_total := 0
	var matched_ace := false
	for card in cards:
		var points := card.hard_points()
		hard_total += points
		if ChipRack.SUIT_KINDS[card.suit] in stakes:
			bonus += points
			if card.rank == 1:
				matched_ace = true
	if matched_ace:
		bonus += total - hard_total
	return total + bonus
