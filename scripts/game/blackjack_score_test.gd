class_name BlackjackScoreTest
extends RefCounted
## 软 A、押注、结算、整趟筹码与关间购买。

const COMMON := ChipRack.Kind.COMMON
const SPADE := ChipRack.Kind.SPADES
const HEART := ChipRack.Kind.HEARTS
const Session := preload("res://scripts/autoload/run_session.gd")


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
	ok = _expect(flip.target, 90, "level1 target") and ok
	ok = _expect(flip.slot_cards.size(), 9, "grid 9") and ok
	ok = _test_start_and_limit() and ok
	ok = _test_rescue() and ok
	ok = _test_stakes() and ok
	ok = _test_live_betting() and ok
	ok = _test_retry_and_conversion() and ok
	ok = _test_forfeit_then_win() and ok
	ok = _test_shop() and ok
	ok = _test_stacked_chips() and ok
	ok = _test_scoring() and ok
	ok = _test_conversion_and_snapshot() and ok
	ok = _test_final_multipliers() and ok
	return ok


static func _test_start_and_limit() -> bool:
	var session := Session.new()
	session.begin_run(7)
	var ok := _expect(session.chips.count(COMMON), 10, "ten starting chips")
	ok = _expect(session.chips.rescues_left, 3, "three rescues per run") and ok
	session.chips.spend_rescue()
	session.clear_run()
	session.begin_run(7)
	ok = _expect(session.chips.count(COMMON), 10, "new run resets chips") and ok
	ok = _expect(session.chips.rescues_left, 3, "new run resets rescues") and ok
	var game := FlipMatch.new()
	game.start_level(0, 7, session.chips, session.deck)
	ok = _expect(BlackjackScore.BUST_LIMIT, 21, "default limit") and ok
	ok = _expect(game.at_bust_limit(), false, "no prompt on fresh deal") and ok
	var ranks := [1, 1, 9, 3, 7, 2]
	for i in ranks.size():
		game.slot_cards[i] = PokerCard.new(PokerCard.Suit.SPADES, ranks[i])
	game.stake(COMMON)
	game.flip(0)
	game.flip(1)
	ok = _expect(game.at_bust_limit(), false, "two aces below limit") and ok
	game.flip(2)
	ok = _expect(game.at_bust_limit(), true, "soft A+A+9 reaches limit") and ok
	ok = _expect(game.hand_score(), 64, "exact raw points independent of score") and ok
	ok = _expect(game.can_stand() and game.can_flip(3), true, "exact limit leaves both choices") and ok
	game.flip(3)
	ok = _expect(game.hand_total(), 14, "extra card hardens soft ace") and ok
	ok = _expect(game.at_bust_limit(), false, "hardening removes prompt") and ok
	game.flip(4)
	ok = _expect(game.at_bust_limit(), true, "hard hand reaches limit again") and ok
	game.flip(5)
	ok = _expect(game.at_bust_limit(), false, "no prompt on bust") and ok
	game.rescue_round(COMMON)
	ok = _expect(game.at_bust_limit(), false, "no prompt on redeal") and ok
	game.slot_cards[0] = PokerCard.new(PokerCard.Suit.HEARTS, 1)
	game.slot_cards[1] = PokerCard.new(PokerCard.Suit.SPADES, 13)
	game.flip(0)
	game.flip(1)
	ok = _expect(game.at_bust_limit() and game.stand(), true, "stand voluntarily at 21") and ok
	ok = _expect(game.at_bust_limit(), false, "no prompt after standing") and ok
	game.advance_after_round()
	ok = _expect(game.at_bust_limit(), false, "no prompt next round") and ok
	game.slot_cards[0] = PokerCard.new(PokerCard.Suit.HEARTS, 4)
	game.slot_cards[1] = PokerCard.new(PokerCard.Suit.SPADES, 6)
	game.stake(COMMON)
	game.flip(0)
	game.flip(1)
	ok = _expect(game.hand_score(), 21, "ten points and one chip score 21") and ok
	ok = _expect(game.at_bust_limit(), false, "score alone never triggers prompt") and ok
	session.free()
	return ok


static func _test_rescue() -> bool:
	var rack := ChipRack.new()
	var game := FlipMatch.new()
	game.start_level(0, 42, rack)
	var ok := _expect(game.rescue_round(COMMON), false, "no rescue while playing")
	rack.reward_win(0)
	rack.leave_shop(0)
	game.flip(0)
	game.stand()
	var banked := game.level_score()
	game.advance_after_round()
	for index in ChipRack.RESCUE_LIMIT:
		_bust(game)
		ok = _expect(game.phase, FlipMatch.Phase.BUST_CHOICE, "await decision") and ok
		game.advance_after_round()
		ok = _expect(game.can_stand() or game.can_flip(8), false, "frozen hand") and ok
		ok = _expect(game.rescue_round(-1), false, "invalid chip") and ok
		var old_cards := game.slot_cards
		ok = _expect(game.rescue_round(SPADE), false, "only common rescues") and ok
		ok = _expect(game.rescue_round(COMMON), true, "rescue") and ok
		ok = _expect(game.rescue_round(COMMON) or game.forfeit_round(), false, "one decision") and ok
		ok = _expect(rack.rescues_left, 2 - index, "rescue limit") and ok
		ok = _expect(game.round_index, 1, "same round") and ok
		ok = _expect(game.level_score(), banked, "bank protected") and ok
		ok = _expect(game.flipped_count(), 0, "fresh hand") and ok
		ok = _expect(game.can_flip(0) and game.can_stake(COMMON), true, "redeal opens flips and bets") and ok
		ok = _expect(game.deck.discard_pile.slice(-9), old_cards, "discard all nine") and ok
	_bust(game)
	ok = _expect(game.round_scores, [banked, 0], "exhausted auto-settle") and ok
	ok = _expect(rack.count(COMMON), 9, "limit independent of inventory") and ok
	game.advance_after_round()
	ok = _expect(game.deck.remaining(), 43, "sixth deal reshuffles") and ok
	ok = _expect(game.deck.discarded(), 0, "discards reused") and ok
	var unknown := 0
	for entry in game.deck_snapshot():
		if entry.state == FlipMatch.DeckEntry.State.UNKNOWN:
			unknown += 1
	ok = _expect(unknown, 52, "no stale grey cards after refill") and ok
	game.start_level(1, 42, rack)
	_bust(game)
	ok = _expect(game.round_scores, [0], "shared across levels") and ok
	game.start_level(2, 42, ChipRack.new())
	_bust(game)
	ok = _expect(game.forfeit_round(), true, "forfeit") and ok
	ok = _expect(game.forfeit_round() or game.rescue_round(0), false, "no second settlement") and ok
	ok = _expect(game.chips.count(COMMON), 10, "forfeit free") and ok
	return ok


static func _test_stakes() -> bool:
	var rack := ChipRack.new(1)
	var game := FlipMatch.new()
	rack.reward_win(0)
	rack.buy(SPADE)
	rack.leave_shop(0)
	game.start_level(1, 42, rack)
	game.slot_cards[0] = PokerCard.new(PokerCard.Suit.SPADES, 8)
	game.slot_cards[1] = PokerCard.new(PokerCard.Suit.HEARTS, 9)
	var ok := _expect(game.stake(SPADE), true, "stake spade")
	ok = _expect(game.flip(0), true, "flip directly after betting") and ok
	ok = _expect(game.can_stake(COMMON), true, "can add after first flip") and ok
	game.flip(1)
	ok = _expect(game.hand_total(), 17, "17 points") and ok
	ok = _expect(game.hand_score(), 50, "(8 x2 + 9) x2 cards") and ok
	game.stand()
	ok = _expect(game.stand(), false, "stand once") and ok
	ok = _expect(game.returned_count, 1, "one returned stake") and ok
	ok = _expect(game.level_score(), 50, "no 21 cap") and ok
	ok = _expect(rack.count(SPADE), 1, "return spade") and ok
	game.advance_after_round()
	game.slot_cards[0] = PokerCard.new(PokerCard.Suit.SPADES, 5)
	game.stake(COMMON)
	game.stake(COMMON)
	game.flip(0)
	ok = _expect(game.hand_score(), 7, "two commons, owned but unbet spade") and ok
	game.stand()
	ok = _expect(rack.count(COMMON), 10, "return all commons") and ok
	game.advance_after_round()
	game.stake(SPADE)
	game.stake(COMMON)
	_bust(game)
	ok = _expect(game.stake_count(), 0, "lost immediately") and ok
	ok = _expect(rack.count(SPADE), 0, "lost special") and ok
	ok = _expect(game.rescue_round(COMMON), true, "rescue third round") and ok
	ok = _expect(rack.count(COMMON), 9, "one fee, common stake returned") and ok
	ok = _expect(rack.count(SPADE), 1, "special returned on rescue") and ok
	ok = _expect(game.rescue_round(COMMON), false, "no duplicate rescue refund") and ok
	ok = _expect(game.stake(COMMON), true, "new bet after rescue") and ok
	ok = _expect(game.stake(COMMON) and game.stake(SPADE), true, "restake refunded chips") and ok
	for i in 7:
		ok = _expect(game.stake(COMMON), true, "remaining common chips can be staked") and ok
	ok = _expect(game.stake(COMMON), false, "no overdraft") and ok
	_bust(game)
	ok = _expect(game.phase, FlipMatch.Phase.ROUND_OVER, "no balance auto-settle") and ok
	ok = _expect(game.returned_count, 0, "no return on bust") and ok
	ok = _expect(game.rescue_round(COMMON), false, "cannot pay with staked common") and ok
	game.advance_after_round()
	ok = _expect(game.level_won, false, "failed attempt") and ok
	ok = _expect(game.reward, 0, "no reward on failure") and ok
	ok = _expect(rack.count(COMMON) + rack.count(SPADE), 0, "no refund before retry") and ok
	ok = _expect(game.retry_refund_count(), 10, "only unreturned stakes") and ok
	ok = _expect(game.claim_retry() and not game.claim_retry(), true, "claim once") and ok
	game.start_level(1, 42, rack)
	ok = _expect(rack.count(COMMON), 9, "retry excludes rescue fee and settled bets") and ok
	ok = _expect(rack.count(SPADE), 1, "retry returns special once") and ok
	ok = _expect(rack.rescues_left, 2, "retry preserves spent rescue") and ok
	return ok


static func _test_live_betting() -> bool:
	var rack := ChipRack.new()
	var pair := ChipRack.Kind.PAIR
	var pure := ChipRack.Kind.ALL_SPADES
	var change := ChipRack.Kind.TO_SPADES
	for kind in [SPADE, pair, pure, change, change]:
		rack.return_chip(kind)
	var game := FlipMatch.new()
	game.start_level(0, 42, rack)
	game.slot_cards[0] = PokerCard.new(PokerCard.Suit.SPADES, 6)
	game.slot_cards[1] = PokerCard.new(PokerCard.Suit.HEARTS, 6)
	var ok := _expect(game.can_stake(COMMON) and not game.stand(), true, "fresh hand permits bets, not stand")
	ok = _expect(game.flip(0), true, "fresh hand flips directly") and ok
	ok = _expect(game.stake(SPADE) and game.stake(COMMON), true, "add after flip") and ok
	ok = _expect(game.hand_score(), 13, "late suit and common on prior card") and ok
	ok = _expect(game.claim_retry() or game.rescue_round(COMMON) or game.forfeit_round(), false, "no manual refund") and ok
	ok = _expect(game.stake_count(), 2, "table retains both stakes") and ok
	ok = _expect(rack.count(COMMON), 9, "no early balance return") and ok
	ok = _expect(game.stake(change), true, "convert after a flip") and ok
	ok = _expect(game.convert_slot(0), false, "no conversion on revealed card") and ok
	ok = _expect(game.flip(1) or game.stand() or game.stake(pair), false, "await hidden target exclusively") and ok
	ok = _expect(game.convert_slot(1) and game.flip(1), true, "convert covered then flip") and ok
	ok = _expect(game.stake(pair) and game.stake(pure), true, "both late hand multipliers") and ok
	ok = _expect(game.hand_score(), 196, "whole hand including prior and later cards") and ok
	ok = _expect(game.hand_total(), 12, "late chips do not change points") and ok
	ok = _expect(game.lock_stand(), true, "freeze before animation") and ok
	ok = _expect(game.stake(COMMON) or game.stake(change) or game.flip(2) or game.lock_stand(), false, "no changes during settlement") and ok
	ok = _expect(game.level_score(), 0, "no credit during animation") and ok
	ok = _expect(game.stand() and not game.stand() and not game.stake(COMMON), true, "stand once and close betting") and ok
	ok = _expect(game.round_scores, [196], "bank final late score") and ok
	ok = _expect(game.returned_count, 4, "all bets except conversion returned") and ok
	ok = _expect(rack.count(change), 1, "one conversion consumed") and ok
	game.advance_after_round()
	for i in 3:
		game.slot_cards[i] = PokerCard.new(PokerCard.Suit.HEARTS, 10)
	game.flip(0)
	game.stake(COMMON)
	game.stake(SPADE)
	game.flip(1)
	game.flip(2)
	ok = _expect(game.stake(COMMON) or game.stake(change), false, "cannot bet on a bust") and ok
	ok = _expect(game.rescue_round(COMMON), true, "rescue late bets") and ok
	ok = _expect([rack.count(COMMON), rack.count(SPADE), rack.count(change)], [9, 1, 1], "only rescue fee and conversion spent") and ok
	for i in LevelCatalog.GRID_SIZE:
		game.slot_cards[i] = PokerCard.new(PokerCard.Suit.CLUBS, 2)
		game.flip(i)
	ok = _expect(game.stake(change), false, "no conversion without a covered target") and ok
	ok = _expect(game.stake(COMMON) and game.stand(), true, "can still bet after last card") and ok
	ok = _expect(game.round_scores, [196, 163], "last-card bet included") and ok
	return ok


static func _test_retry_and_conversion() -> bool:
	var session := Session.new()
	session.begin_run(1047)
	var rack := session.chips
	rack.reward_win(0)
	var ok := _expect(rack.buy(ChipRack.Kind.TO_SPADES), true, "buy one consumable")
	session.advance_after_win()
	var game := FlipMatch.new()
	var seed_value := session.run_seed ^ 9973
	game.start_level(1, seed_value, rack, session.deck)
	var original := game.slot_cards[0]
	ok = _expect(original.suit != PokerCard.Suit.SPADES, true, "different initial suit") and ok
	game.stake(ChipRack.Kind.TO_SPADES)
	game.convert_slot(0)
	game.flip(0)
	game.stake(COMMON)
	_bust(game)
	ok = _expect(game.rescue_round(COMMON), true, "rescue after conversion") and ok
	ok = _expect(rack.count(ChipRack.Kind.TO_SPADES), 0, "rescue excludes consumable") and ok
	ok = _expect(original.suit, PokerCard.Suit.SPADES, "rescue keeps converted suit") and ok
	ok = _expect(rack.count(COMMON), 9, "rescued stake immediately available") and ok
	game.flip(0)
	game.stake(COMMON)
	_bust(game)
	ok = _expect(game.forfeit_round(), true, "decline second rescue") and ok
	ok = _expect(rack.count(COMMON), 8, "forfeit keeps loss") and ok
	ok = _expect(session.retry_level(game), false, "no early retry") and ok
	game.advance_after_round()
	for i in 8:
		game.stake(COMMON)
	_bust(game)
	game.advance_after_round()
	_bust(game)
	game.advance_after_round()
	ok = _expect(rack.count(COMMON), 0, "losses persist until retry click") and ok
	ok = _expect(game.retry_refund_count(), 9, "forfeit and exhausted balance both eligible") and ok
	ok = _expect(session.retry_level(game), true, "retry click refunds level") and ok
	ok = _expect(session.retry_level(game), false, "repeat click blocked") and ok
	ok = _expect(game.retry_refund_count(), 0, "retry empties ledger") and ok
	game.start_level(1, seed_value, rack, session.deck)
	ok = _expect(rack.count(COMMON), 9, "fee never refunded") and ok
	ok = _expect(rack.rescues_left, 2, "retry does not replenish rescue limit") and ok
	ok = _expect(rack.count(ChipRack.Kind.TO_SPADES), 0, "retry excludes consumable") and ok
	ok = _expect(game.slot_cards[0] == original and original.suit == PokerCard.Suit.SPADES, true, "retry keeps same converted entity") and ok
	session.free()
	return ok


static func _test_forfeit_then_win() -> bool:
	var rack := ChipRack.new()
	var game := FlipMatch.new()
	game.start_level(0, 42, rack)
	game.stake(COMMON)
	_bust(game)
	game.forfeit_round()
	game.advance_after_round()
	for round_i in 2:
		for i in 3:
			game.slot_cards[i] = PokerCard.new(PokerCard.Suit.SPADES, 5)
			game.flip(i)
		game.stand()
		game.advance_after_round()
	var ok := _expect(game.level_won and not game.claim_retry(), true, "winner cannot refund forfeits")
	ok = _expect(game.retry_refund_count(), 0, "discard losses when leaving won level") and ok
	rack.leave_shop(0)
	game.start_level(1, 42, rack)
	for round_i in 3:
		_bust(game)
		game.forfeit_round()
		game.advance_after_round()
	ok = _expect(game.claim_retry(), true, "retry with no new stakes") and ok
	ok = _expect(rack.count(COMMON), 11, "retry never refunds prior level") and ok
	return ok


static func _test_shop() -> bool:
	var game := FlipMatch.new()
	var rack := ChipRack.new(1)
	var ok := _expect(rack.buy(SPADE), false, "no shop at start")
	# 不押注时连续三轮恰好过线：15×2×3、20×2×3、18×3×3。
	var reference_hands := [[7, 8], [10, 10], [5, 6, 7]]
	var expected_targets := [90, 120, 162]
	for level in LevelCatalog.LEVEL_COUNT:
		game.start_level(level, 7, rack)
		ok = _expect(game.target, expected_targets[level], "target %d" % level) and ok
		var before := rack.count(COMMON)
		for i in LevelCatalog.ROUNDS_PER_LEVEL:
			for slot in reference_hands[level].size():
				game.slot_cards[slot] = PokerCard.new(slot as PokerCard.Suit, reference_hands[level][slot])
				game.flip(slot)
			game.stand()
			game.advance_after_round()
		game.advance_after_round()
		ok = _expect(game.level_score(), game.target, "exact target") and ok
		ok = _expect(game.level_won, true, "won level %d" % level) and ok
		ok = _expect(rack.reward_win(level), false, "reward once") and ok
		ok = _expect(rack.count(COMMON), before + 2, "reward amount") and ok
		if level == 0:
			ok = _expect(rack.buy(-1) or rack.buy(COMMON), false, "invalid shop item") and ok
			ok = _expect(rack.buy(HEART), false, "cannot buy unlisted item") and ok
			ok = _expect(rack.buy(SPADE) and rack.buy(SPADE), true, "buy two") and ok
			ok = _expect(rack.count(COMMON), 8, "correct price") and ok
			for i in 4:
				ok = _expect(rack.buy(SPADE), true, "spend remaining balance") and ok
			ok = _expect(rack.buy(SPADE), false, "insufficient funds") and ok
			ok = _expect(rack.count(COMMON), 0, "no overdraft on purchase") and ok
			ok = _expect(rack.refreshes_left, 2, "buying does not spend refreshes") and ok
			for n in 3:
				ok = _expect(rack.offers.size(), 3, "three offers") and ok
				for kind in rack.offers:
					ok = _expect(rack.offers.count(kind), 1, "unique offers") and ok
				ok = _expect(rack.refresh_shop(), n < 2, "refresh cap") and ok
			ok = _expect(rack.count(COMMON), 0, "refresh free") and ok
			rack.leave_shop(level)
		elif level == 1:
			ok = _expect(rack.refreshes_left, 2, "new store refreshes") and ok
			ok = _expect(rack.leave_shop(level), true, "skip shop") and ok
			ok = _expect(rack.buy(HEART) or rack.refresh_shop(), false, "shop closed") and ok
		else:
			ok = _expect(rack.buy(HEART), false, "no shop after final") and ok
	return ok


static func _test_stacked_chips() -> bool:
	var game := FlipMatch.new()
	var rack := ChipRack.new(1)
	rack.reward_win(0)
	rack.buy(SPADE)
	rack.buy(SPADE)
	rack.leave_shop(0)
	game.start_level(1, 42, rack)
	game.slot_cards[0] = PokerCard.new(PokerCard.Suit.SPADES, 8)
	game.slot_cards[1] = PokerCard.new(PokerCard.Suit.HEARTS, 9)
	var hand := game.slot_cards.slice(0, 2)
	var ok := _expect(BlackjackScore.score(hand, []), 34, "17 points x2 cards")
	ok = _expect(BlackjackScore.score(hand, [SPADE, SPADE, COMMON]), 83, "(8 x4 + 9) x2 + 1") and ok
	ok = _expect(BlackjackScore.score(hand, [COMMON, SPADE, SPADE]), 83, "bet order irrelevant") and ok
	ok = _expect(BlackjackScore.score(hand, [COMMON, COMMON]), 36, "17 x2 + 2 commons") and ok
	ok = _expect(game.stake(SPADE) and game.stake(SPADE), true, "stake same suit twice") and ok
	ok = _expect(game.stake(SPADE), false, "no third chip in inventory") and ok
	ok = _expect(rack.count(SPADE), 0, "both spades on table") and ok
	game.flip(0)
	game.flip(1)
	ok = _expect(game.hand_total(), 17, "stack does not change points") and ok
	ok = _expect(game.hand_score(), 82, "(8 x4 + 9) x2 cards") and ok
	ok = _expect(game.tally.steps[0].subtotal, 25, "first double") and ok
	ok = _expect(game.tally.steps[1].multiplier, 4, "second multiplier") and ok
	ok = _expect(game.tally.steps[1].bonus, 16, "second double adds 16") and ok
	ok = _expect(game.level_score(), 0, "preview does not bank") and ok
	game.stand()
	ok = _expect(game.level_score(), 82, "bank final total only") and ok
	ok = _expect(rack.count(SPADE), 2, "both spades returned") and ok
	game.advance_after_round()
	game.stake(SPADE)
	game.stake(SPADE)
	_bust(game)
	ok = _expect(game.lost_count, 2, "stack lost on bust") and ok
	ok = _expect(game.tally.steps.size(), 2, "bust keeps both effects for display") and ok
	ok = _expect(game.tally.steps[1].subtotal, 0, "no score on bust") and ok
	ok = _expect(game.rescue_round(COMMON), true, "rescue after stack lost") and ok
	ok = _expect(rack.count(SPADE), 2, "rescue returns each stacked chip") and ok
	ok = _expect(rack.count(COMMON), 7, "stack rescue fee spent") and ok
	ok = _expect(game.tally.steps.is_empty(), true, "fresh tally on redeal") and ok
	return ok


static func _test_scoring() -> bool:
	var cards: Array[PokerCard] = [
		PokerCard.new(PokerCard.Suit.HEARTS, 1),
		PokerCard.new(PokerCard.Suit.SPADES, 1),
		PokerCard.new(PokerCard.Suit.SPADES, 9),
	]
	var ok := _expect(BlackjackScore.score(cards, []), 63, "21 x3 cards, no chips")
	ok = _expect(BlackjackScore.score(cards, [SPADE]), 123, "matched A takes 11") and ok
	ok = _expect(BlackjackScore.score(cards, [SPADE, HEART, COMMON]), 127, "two suits") and ok
	ok = _expect(BlackjackScore.score(cards, [HEART, SPADE, COMMON, SPADE]), 247, "best soft A x4") and ok
	ok = _expect(BlackjackScore.score(cards, [SPADE, SPADE, SPADE]), 483, "two matched cards x8") and ok
	var sequence := BlackjackScore.evaluate(cards, [COMMON, SPADE, ChipRack.Kind.CLUBS, SPADE])
	ok = _expect(sequence.steps[2].bonus, 0, "unmatched suit no gain") and ok
	ok = _expect(sequence.face_score, 81, "suit-adjusted card total") and ok
	ok = _expect(sequence.scaled_score, 243, "81 x3 cards") and ok
	ok = _expect(sequence.steps[0].subtotal, 244, "first common scores last") and ok
	ok = _expect(sequence.value, 244, "common not multiplied by card count") and ok
	cards.append(PokerCard.new(PokerCard.Suit.CLUBS, 3))
	ok = _expect(BlackjackScore.score(cards, [SPADE]), 96, "matched A must take 1") and ok
	cards.append(PokerCard.new(PokerCard.Suit.CLUBS, 10))
	ok = _expect(BlackjackScore.score(cards, [SPADE, COMMON]), 0, "bust no bonus") and ok
	return ok


static func _test_conversion_and_snapshot() -> bool:
	var deck := PokerDeck.new()
	var rack := ChipRack.new(0)
	rack.reward_win(0)
	var ok := _expect(rack.buy(ChipRack.Kind.TO_SPADES), true, "buy conversion")
	rack.leave_shop(0)
	var game := FlipMatch.new()
	game.start_level(1, 1047 ^ 9973, rack, deck)
	var card := game.slot_cards[0]
	var original := card.suit
	var id := deck.cards.find(card)
	var rank := card.rank
	var old := game.deck_snapshot()
	ok = _expect(old.size(), 52, "all physical cards listed") and ok
	for entry in old:
		if entry.state != FlipMatch.DeckEntry.State.UNKNOWN:
			ok = _expect(entry.state, FlipMatch.DeckEntry.State.UNKNOWN, "no hidden slot leak") and ok
	ok = _expect(game.stake(ChipRack.Kind.TO_SPADES), true, "await target") and ok
	ok = _expect(game.flip(0) or game.convert_slot(-1), false, "valid target required") and ok
	ok = _expect(game.convert_slot(0) and not game.convert_slot(1), true, "one conversion") and ok
	ok = _expect(card.suit, PokerCard.Suit.SPADES, "converted to spades") and ok
	ok = _expect(card.rank, rank, "rank preserved") and ok
	ok = _expect(game.flipped_count(), 0, "conversion does not reveal") and ok
	ok = _expect(game.deck_snapshot()[id].card.suit, original, "hide converted rank until flip") and ok
	ok = _expect(game.deck_snapshot()[id].card.converted, false, "hidden conversion does not leak via seal") and ok
	game.flip(0)
	ok = _expect(game.deck_snapshot()[id].state, FlipMatch.DeckEntry.State.REVEALED, "opened snapshot") and ok
	ok = _expect(game.deck_snapshot()[id].card.converted, true, "revealed card gets seal") and ok
	game.stand()
	ok = _expect(rack.count(ChipRack.Kind.TO_SPADES), 0, "spent conversion not returned") and ok
	ok = _expect(game.deck_snapshot()[id].state, FlipMatch.DeckEntry.State.DISCARDED, "settled snapshot") and ok
	ok = _expect(game.deck_snapshot()[id].card.converted, true, "discarded card keeps seal") and ok
	game.start_level(2, 1, rack, deck)
	ok = _expect(deck.cards[id] == card and card.suit == PokerCard.Suit.SPADES, true, "identity across levels") and ok
	ok = _expect(game.deck_snapshot()[id].state, FlipMatch.DeckEntry.State.UNKNOWN, "reshuffle clears grey") and ok
	var duplicates := 0
	for item in deck.cards:
		if item.rank == rank and item.suit == PokerCard.Suit.SPADES:
			duplicates += 1
	ok = _expect(duplicates, 2, "identical faces remain distinct") and ok
	game.start_level(2, 1047 ^ 9973, rack, deck)
	ok = _expect(game.slot_cards[0] == card and card.converted, true, "redealt entity keeps seal") and ok
	var known := game.deck_snapshot()[id].card
	rack.return_chip(ChipRack.Kind.TO_HEARTS)
	rack.return_chip(ChipRack.Kind.TO_DIAMONDS)
	for kind in [ChipRack.Kind.TO_HEARTS, ChipRack.Kind.TO_DIAMONDS]:
		ok = _expect(game.stake(kind) and game.convert_slot(0), true, "replace prior suit") and ok
		var hidden := game.deck_snapshot()[id].card
		ok = _expect(hidden.converted and hidden.suit == known.suit, true, "only previous conversion public") and ok
	game.flip(0)
	var visible := game.deck_snapshot()[id].card
	ok = _expect(visible.converted and visible.suit == PokerCard.Suit.DIAMONDS, true, "latest seal only") and ok
	ok = _expect(visible.rank, rank, "repeated conversion keeps original rank") and ok
	ok = _expect(old[id].card.converted, false, "original public snapshot unchanged") and ok
	ok = _expect(known.suit, PokerCard.Suit.SPADES, "last known snapshot unchanged") and ok
	return ok


static func _test_final_multipliers() -> bool:
	var cards: Array[PokerCard] = [
		PokerCard.new(PokerCard.Suit.SPADES, 6),
		PokerCard.new(PokerCard.Suit.SPADES, 6),
	]
	var pair := ChipRack.Kind.PAIR
	var pure := ChipRack.Kind.ALL_SPADES
	var tally := BlackjackScore.evaluate(cards, [pair, COMMON, SPADE, pure])
	var ok := _expect(tally.card_points, [6, 6], "raw card steps")
	ok = _expect(tally.steps[0].subtotal, 98, "pair after common") and ok
	ok = _expect(tally.value, 196, "(12 x2 x2 +1) x2 x2") and ok
	ok = _expect(BlackjackScore.score(cards, [pure, pure, HEART]), 96, "two pure chips double twice") and ok
	cards[1].suit = PokerCard.Suit.HEARTS
	ok = _expect(BlackjackScore.score(cards, [pure, pair]), 48, "mixed suit only pair") and ok
	cards.append(PokerCard.new(PokerCard.Suit.CLUBS, 10))
	ok = _expect(BlackjackScore.score(cards, [pair, COMMON]), 0, "pair cannot save bust") and ok
	var court: Array[PokerCard] = [
		PokerCard.new(PokerCard.Suit.HEARTS, 11),
		PokerCard.new(PokerCard.Suit.SPADES, 12),
	]
	ok = _expect(BlackjackScore.score(court, [pair]), 80, "J and Q both count as ten") and ok
	court[1].rank = 13
	ok = _expect(BlackjackScore.score(court, [SPADE, pair]), 120, "J and K pair before suit bonus") and ok
	court[0].rank = 5
	ok = _expect(BlackjackScore.score(court, [HEART, pair]), 40, "doubled five does not pair with ten") and ok
	var aces: Array[PokerCard] = [
		PokerCard.new(PokerCard.Suit.HEARTS, 1),
		PokerCard.new(PokerCard.Suit.SPADES, 1),
	]
	var soft := BlackjackScore.evaluate(aces, [SPADE, pair])
	ok = _expect(soft.card_points, [1, 11], "ordered soft ace steps") and ok
	ok = _expect(soft.value, 46, "one and eleven do not pair") and ok
	aces.append(PokerCard.new(PokerCard.Suit.CLUBS, 10))
	ok = _expect(BlackjackScore.score(aces, [pair]), 72, "two hard aces do pair") and ok
	return ok


static func _bust(game: FlipMatch) -> void:
	for i in LevelCatalog.GRID_SIZE:
		if game.can_flip(i):
			game.flip(i)
		if game.phase != FlipMatch.Phase.PLAYING:
			break


static func _expect(actual, expected, label: String) -> bool:
	if actual != expected:
		push_error("BlackjackScoreTest FAIL %s: got %s expected %s" % [label, str(actual), str(expected)])
		return false
	print("BlackjackScoreTest OK %s" % label)
	return true
