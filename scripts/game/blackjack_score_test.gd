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
	ok = _test_rescue() and ok
	return ok


static func _test_rescue() -> bool:
	var rack := ChipRack.new()
	var game := FlipMatch.new()
	game.start_level(0, 42, rack)
	var ok := _expect(game.rescue_round(1), false, "no rescue while playing")
	game.flip(0)
	game.stand()
	var banked := game.level_score()
	game.advance_after_round()
	for index in [1, 0, 2]:
		_bust(game)
		ok = _expect(game.phase, FlipMatch.Phase.BUST_CHOICE, "await decision") and ok
		game.advance_after_round()
		ok = _expect(game.can_stand() or game.can_flip(8), false, "frozen hand") and ok
		ok = _expect(game.rescue_round(-1), false, "invalid chip") and ok
		var old_cards := game.slot_cards
		ok = _expect(game.rescue_round(index), true, "rescue") and ok
		ok = _expect(game.rescue_round(2) or game.forfeit_round(), false, "one decision") and ok
		ok = _expect(game.round_index, 1, "same round") and ok
		ok = _expect(game.level_score(), banked, "bank protected") and ok
		ok = _expect(game.flipped_count(), 0, "fresh hand") and ok
		ok = _expect(game.deck.discard_pile.slice(-9), old_cards, "discard all nine") and ok
	_bust(game)
	ok = _expect(game.round_scores, [banked, 0], "exhausted auto-settle") and ok
	game.advance_after_round()
	ok = _expect(game.deck.remaining(), 43, "sixth deal reshuffles") and ok
	ok = _expect(game.deck.discarded(), 0, "discards reused") and ok
	game.start_level(1, 42, rack)
	_bust(game)
	ok = _expect(game.round_scores, [0], "shared across levels") and ok
	game.start_level(2, 42, ChipRack.new())
	_bust(game)
	ok = _expect(game.forfeit_round(), true, "forfeit") and ok
	ok = _expect(game.forfeit_round() or game.rescue_round(0), false, "no second settlement") and ok
	ok = _expect(game.chips.remaining(ChipRack.Effect.REDEAL_ROUND), 3, "forfeit free") and ok
	return ok


static func _bust(game: FlipMatch) -> void:
	for i in LevelCatalog.GRID_SIZE:
		if not game.flip(i):
			break


static func _expect(actual, expected, label: String) -> bool:
	if actual != expected:
		push_error("BlackjackScoreTest FAIL %s: got %s expected %s" % [label, str(actual), str(expected)])
		return false
	print("BlackjackScoreTest OK %s" % label)
	return true
