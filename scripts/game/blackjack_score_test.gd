class_name BlackjackScoreTest
extends RefCounted
## 软 A 与爆牌规则烟测。


static func run_all() -> bool:
	var ok := true
	var a10: Array[int] = [1, 10]
	var aa9: Array[int] = [1, 1, 9]
	var a610: Array[int] = [1, 6, 10]
	var kq: Array[int] = [13, 12]
	ok = _expect(BlackjackScore.total_from_ranks(a10), 21, "A+10") and ok
	ok = _expect(BlackjackScore.total_from_ranks(aa9), 21, "A+A+9") and ok
	ok = _expect(BlackjackScore.total_from_ranks(a610), 17, "A soft then hard") and ok
	ok = _expect(BlackjackScore.total_from_ranks(kq), 20, "KQ") and ok
	ok = _expect(BlackjackScore.is_bust(22), true, "bust 22") and ok
	ok = _expect(BlackjackScore.is_bust(21), false, "21 ok") and ok
	var deck := PokerDeck.new()
	deck.setup(42)
	ok = _expect(deck.remaining(), 52, "deck 52") and ok
	var nine := deck.draw_many(9)
	ok = _expect(nine.size(), 9, "draw 9") and ok
	ok = _expect(deck.remaining(), 43, "after draw") and ok
	var flip := FlipMatch.new()
	flip.start_level(0, 7)
	ok = _expect(flip.target, 40, "level1 target") and ok
	ok = _expect(flip.slot_cards.size(), 9, "grid 9") and ok
	return ok


static func _expect(actual, expected, label: String) -> bool:
	if actual != expected:
		push_error("BlackjackScoreTest FAIL %s: got %s expected %s" % [label, str(actual), str(expected)])
		return false
	print("BlackjackScoreTest OK %s" % label)
	return true
