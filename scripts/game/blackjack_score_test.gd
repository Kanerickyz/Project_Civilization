class_name BlackjackScoreTest
extends RefCounted

const Kind := RoundRewards.Kind
const Phase := FlipMatch.Phase


static func run_all() -> bool:
	var scores_ok := _test_scores()
	var pool_ok := _test_pool()
	var preview_ok := _test_preview_and_retry()
	var order_ok := _test_sort()
	var bust_ok := _test_bust_route()
	var progression_ok := _test_progression()
	return scores_ok and pool_ok and preview_ok and order_ok and bust_ok and progression_ok


static func _test_scores() -> bool:
	var ok := _expect(_evaluate([1, 10]).value, 42, "first hand base 21 × 2")
	ok = _expect(_evaluate([1, 10, 3]).points, 14, "soft ace can turn hard") and ok
	ok = _expect(_evaluate([1, 1], [], 26).card_points, [11, 11], "two soft aces fit raised limit") and ok
	ok = _expect(_evaluate([1, 1, 4], [Kind.EXACT], 26).value, 156, "exact match uses raised limit") and ok
	ok = _expect(_evaluate([1, 10], [Kind.EXACT], 26).value, 42, "21 is no longer exact") and ok
	ok = _expect(_evaluate([10, 10, 2], [Kind.PAIR]).value, 0, "bust ignores bonuses") and ok
	ok = _expect(_evaluate([10, 11], [Kind.PAIR]).value, 40, "ten and jack are distinct ranks") and ok
	ok = _expect(_evaluate([12, 13], [Kind.PAIR]).value, 40, "queen and king are distinct ranks") and ok
	ok = _expect(_evaluate([1, 1], [Kind.PAIR]).value, 28, "aces pair despite soft vs hard points") and ok
	ok = _expect(_evaluate([5, 5, 5], [Kind.PAIR, Kind.TRIPS]).value, 90, "trips do not count as pair") and ok
	ok = _expect(_evaluate([4, 4, 4, 4], [Kind.PAIR, Kind.TWO_PAIR, Kind.TRIPS]).value, 64, "four of a kind not split into groups") and ok
	ok = _expect(_evaluate([1, 2, 3], [Kind.STRAIGHT]).value, 86, "ace can be low") and ok
	ok = _expect(_evaluate([12, 13, 1], [Kind.STRAIGHT]).value, 113, "ace can be high") and ok
	ok = _expect(_evaluate([13, 1, 2], [Kind.STRAIGHT]).value, 39, "straight cannot wrap king-ace-two") and ok
	ok = _expect(_evaluate([2, 4, 2], [Kind.STRAIGHT]).value, 24, "repeated rank does not fill the gap") and ok
	ok = _expect(_evaluate([3], [Kind.FLUSH], 21, true).value, 3, "flush requires two or more cards") and ok
	ok = _expect(_evaluate([3, 5], [Kind.FLUSH], 21, true).value, 24, "two cards of one suit qualify") and ok
	ok = _expect(_evaluate([3, 5], [Kind.FLUSH]).value, 16, "mixed suits do not qualify") and ok
	var two_pair := _evaluate([2, 2, 4, 4], [Kind.PAIR, Kind.TWO_PAIR])
	ok = _expect(two_pair.steps.size(), 2, "two pairs trigger both distinct effects") and ok
	ok = _expect(BlackjackScore.display_units(two_pair.steps[0].after_units), "57.6", "first subtotal stays decimal") and ok
	ok = _expect(BlackjackScore.display_units(two_pair.score_units), "86.4", "second multiplier uses unrounded subtotal") and ok
	ok = _expect(two_pair.value, 86, "admit integer exactly once") and ok
	return ok


static func _test_pool() -> bool:
	var rewards := RoundRewards.new(7)
	var cards_in_pool: Dictionary[RoundRewards.Kind, bool] = {}
	var ok := _expect(RoundRewards.TITLES.size(), 17, "17 reward definitions")
	for kind: RoundRewards.Kind in RoundRewards.TITLES:
		rewards.claim(int(kind), kind)
	ok = _expect(rewards.unlocked().size(), 9, "exactly nine permanent perks") and ok
	ok = _expect(rewards.offers_for(0).is_empty(), true, "claimed node has no offers") and ok
	for node in range(20, 40):
		var offers := rewards.offers_for(node)
		var unique := {}
		for kind in offers:
			unique[kind] = true
			cards_in_pool[kind] = true
			ok = _expect(RoundRewards.needs_card(kind), true, "unlocked perks excluded") and ok
		ok = _expect(unique.size(), 3, "each offer has three distinct candidates") and ok
	return _expect(cards_in_pool.size(), 8, "one-shot choices remain available") and ok


static func _test_preview_and_retry() -> bool:
	var convert := _open_offer(Kind.HEARTS)
	if convert == null:
		return false
	var ok := _expect(convert.preview_cards().is_empty(), true, "faces not exposed before commitment")
	ok = _expect(convert.choose_reward(Kind.HEARTS), true, "commit to suit preview") and ok
	var offered_cards := convert.preview_cards()
	var original := offered_cards[4]
	var remaining := convert.deck.remaining()
	ok = _expect(offered_cards.size(), 9, "preview the complete hand") and ok
	ok = _expect(convert.confirm_preview(9) or convert.flip(4) or convert.advance_after_round(), false, "preview accepts only card selection") and ok
	ok = _expect(convert.confirm_preview(4) and not convert.confirm_preview(5), true, "confirm exactly once") and ok
	ok = _expect(convert.slot_cards.size() == offered_cards.size() and
			offered_cards.all(func(card: PokerCard) -> bool: return card in convert.slot_cards),
			true, "deal uses the same nine entities") and ok
	ok = _expect(convert.deck.remaining(), remaining, "no second draw") and ok
	ok = _expect(original.converted and original.suit == PokerCard.Suit.HEARTS, true, "target has new suit and seal") and ok
	ok = _expect(convert.slot_face_up.count(1), 0, "changing a suit never flips a card") and ok
	# Finish this and the next hand with only one card, ensuring the first level fails.
	_settle_one(convert)
	_take_first(convert)
	_settle_one(convert)
	convert.advance_after_round()
	ok = _expect(convert.phase, Phase.LEVEL_OVER, "failure does not offer a reward") and ok
	ok = _expect(convert.retry_level() and not convert.retry_level(), true, "retry starts same level once") and ok
	ok = _expect([convert.level_index, convert.round_index, convert.level_score()], [0, 0, 0], "retry resets only current level progress") and ok
	ok = _expect(original in convert.deck.cards and original.converted, true, "conversion survives reshuffle and retry") and ok
	_settle_one(convert)
	ok = _expect(convert.has_next_reward(), false, "retry does not re-award a claimed node") and ok
	convert.advance_after_round()
	ok = _expect(convert.phase, Phase.PREVIEWING, "claimed node goes straight to next hand preview") and ok

	var mark := _open_offer(Kind.MARK)
	if mark == null:
		return false
	mark.choose_reward(Kind.MARK)
	var card := mark.preview_cards()[8]
	ok = _expect(mark.confirm_preview(8) and mark.marked_card == card and card in mark.slot_cards, true, "mark follows selected entity") and ok
	_settle_one(mark)
	_take_first(mark, Kind.MARK)
	ok = _expect(mark.marked_card, null, "mark does not persist to later hands") and ok
	return ok


static func _test_sort() -> bool:
	var game := _open_offer(Kind.SORT_RANK)
	if game == null:
		return false
	game.choose_reward(Kind.SORT_RANK)
	game.rewards.claim(999, Kind.SORT_SUIT)
	game.begin_play()
	game.flip(7)
	game.flip(2)
	var ok := _expect(game.phase, Phase.PLAYING, "fixture can still sort")
	var before := game.slot_cards.duplicate()
	var revealed := [game.slot_cards[7], game.slot_cards[2]]
	var score := game.tally.value
	game.sort_hand(Kind.SORT_RANK)
	for i in range(1, game.slot_cards.size()):
		ok = _expect(game.slot_cards[i - 1].rank <= game.slot_cards[i].rank, true, "ascending face rank") and ok
	game.sort_hand(Kind.SORT_SUIT)
	var suit_order := [PokerCard.Suit.SPADES, PokerCard.Suit.HEARTS, PokerCard.Suit.CLUBS, PokerCard.Suit.DIAMONDS]
	for i in range(1, game.slot_cards.size()):
		ok = _expect(suit_order.find(game.slot_cards[i - 1].suit) <= suit_order.find(game.slot_cards[i].suit), true, "suit order") and ok
	for card in before:
		ok = _expect(game.slot_cards.count(card), 1, "keeps each physical card") and ok
	for i in game.flipped_order.size():
		ok = _expect(game.slot_cards[game.flipped_order[i]], revealed[i], "reveal order follows physical card") and ok
		ok = _expect(game.can_flip(game.flipped_order[i]), false, "revealed card stays revealed") and ok
	ok = _expect(game.slot_face_up.count(1), 2, "sorting never flips") and ok
	ok = _expect(game.tally.value, score, "sorting never changes tally") and ok
	ok = _expect(game.lock_stand() and not game.sort_hand(Kind.SORT_RANK), true, "settlement freezes sorting") and ok
	return ok


static func _test_bust_route() -> bool:
	var game := FlipMatch.new(12)
	game.begin_play()
	for slot in 3:
		game.slot_cards[slot] = PokerCard.new(slot as PokerCard.Suit, 10)
		game.flip(slot)
	var ok := _expect(game.phase == Phase.ROUND_OVER and game.round_scores == [0], true, "bust automatically banks zero")
	ok = _expect(not game.can_flip(3) and not game.stand(), true, "no additional actions or score after bust") and ok
	ok = _expect(game.has_next_reward() and game.advance_after_round(), true, "nonterminal bust still grants an offer") and ok
	return _expect(game.reward_offers().size(), 3, "three options after bust") and ok


static func _test_progression() -> bool:
	var game := FlipMatch.new(12)
	var ok := _expect(game.phase == Phase.PREVIEWING and game.reward_offers().is_empty(), true, "no offer before first deal")
	for level in LevelCatalog.level_count():
		var target := LevelCatalog.target_for(level)
		ok = _expect(game.target, target, "unchanged level target") and ok
		for round_index in LevelCatalog.ROUNDS_PER_LEVEL:
			ok = _expect(game.begin_play(), true, "each hand opens with a preview") and ok
			var ranks := [2, 3, 4, 5, 6]
			for i in ranks.size():
				game.slot_cards[i] = PokerCard.new((i % 4) as PokerCard.Suit, ranks[i])
				game.flip(i)
			ok = _expect(game.lock_stand() and game.stand() and not game.stand(), true, "settle once") and ok
			if round_index == LevelCatalog.ROUNDS_PER_LEVEL - 1 and not LevelCatalog.is_final_level(level):
				ok = _expect(game.has_next_reward() and game.next_level_index() == level + 1 and game.next_round_index() == 0, true, "cross-level reward destination") and ok
				var before := game.deck.remaining()
				game.advance_after_round()
				ok = _expect(game.deck.remaining(), before, "cross-level reward does not draw before choice") and ok
				var before_total := game.deck.cards.size()
				_select_first(game)
				ok = _expect(game.deck.remaining(), game.deck.cards.size() - 9, "reward resolution draws one hand when crossing levels") and ok
				ok = _expect(before_total - game.deck.cards.size() in [0, 1], true, "at most one card torn") and ok
			else:
				_take_first(game)
		if not LevelCatalog.is_final_level(level):
			ok = _expect(game.level_index == level + 1 and game.round_scores.is_empty(), true, "reward followed by next level first deal") and ok
	ok = _expect(game.phase == Phase.LEVEL_OVER and game.level_won and not game.retry_level(), true, "final win has no reward, no retry") and ok
	ok = _expect(game.reward_offers().is_empty() and not game.advance_after_round(), true, "final hand cannot grant another choice") and ok

	var raised := _open_offer(Kind.RAISE_LIMIT)
	if raised == null:
		return false
	raised.choose_reward(Kind.RAISE_LIMIT)
	_settle_one(raised)
	_take_first(raised)
	_settle_one(raised)
	raised.advance_after_round()
	raised.retry_level()
	ok = _expect(raised.bust_limit(), 26, "permanent cap survives retry") and ok
	return _expect(FlipMatch.new(12).bust_limit(), 21, "fresh run clears perks") and ok


static func _evaluate(ranks: Array[int], effects: Array[RoundRewards.Kind] = [], limit: int = 21, same_suit: bool = false) -> BlackjackScore:
	var cards: Array[PokerCard] = []
	for i in ranks.size():
		cards.append(PokerCard.new((0 if same_suit else i % 4) as PokerCard.Suit, ranks[i]))
	return BlackjackScore.evaluate(cards, effects, limit)


static func _open_offer(kind: RoundRewards.Kind) -> FlipMatch:
	for seed_value in 100:
		var game := FlipMatch.new(seed_value)
		_settle_one(game)
		game.advance_after_round()
		if kind in game.reward_offers():
			return game
	push_error("No fixture seed offers reward %s" % kind)
	return null


static func _settle_one(game: FlipMatch) -> void:
	game.begin_play()
	game.flip(0)
	game.lock_stand()
	game.stand()


static func _take_first(game: FlipMatch, skip: RoundRewards.Kind = Kind.NONE) -> void:
	game.advance_after_round()
	_select_first(game, skip)


static func _select_first(game: FlipMatch, skip: RoundRewards.Kind = Kind.NONE) -> void:
	for kind in game.reward_offers():
		if kind == skip:
			continue
		game.choose_reward(kind)
		if game.phase == Phase.SELECTING_CARD:
			game.confirm_preview(0)
		elif game.phase == Phase.SELECTING_FROM_DECK:
			for entry in game.deck_snapshot():
				if game.confirm_deck_card(entry.card.identity()):
					break
		break


static func _expect(actual: Variant, expected: Variant, label: String) -> bool:
	if actual != expected:
		push_error("BlackjackScoreTest FAIL %s: got %s expected %s" % [label, str(actual), str(expected)])
		return false
	return true
