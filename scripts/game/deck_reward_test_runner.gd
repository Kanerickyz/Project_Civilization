extends SceneTree

const Kind := RoundRewards.Kind
const Phase := FlipMatch.Phase

var _failed := false


func _initialize() -> void:
	_test_scoring()
	_test_enchant()
	_test_tear()
	_test_crossing()
	_test_floor_and_pool()
	if not _failed:
		print("DECK_REWARD_TEST_OK")
	quit(1 if _failed else 0)


func _test_scoring() -> void:
	var tally := BlackjackScore.evaluate([_card(10), _card(8, true)])
	_check([tally.points, tally.face_points, tally.value] == [2, 18, 36], "10 minus enchanted 8 still scores 18 × 2")
	tally = BlackjackScore.evaluate([_card(1, true)])
	_check([tally.points, tally.face_points, tally.value] == [-11, 11, 11], "negative risk, same ace value on both sides")
	tally = BlackjackScore.evaluate([_card(1), _card(1, true), _card(10), _card(10)], [Kind.PAIR])
	_check(tally.card_points == [11, 11, 10, 10] and tally.points == 20
			and tally.face_points == 42 and tally.value == 201, "two aces use matching magnitudes and retain real-rank pairs")
	tally = BlackjackScore.evaluate([_card(1), _card(10), _card(3), _card(3, true)], [Kind.EXACT])
	_check(tally.card_points == [11, 10, 3, 3] and tally.points == 21 and tally.value == 216,
			"ordinary A is soft after enchanted offset; exact uses risk, not sum of faces")
	tally = BlackjackScore.evaluate([_card(10), _card(10), _card(9), _card(8, true)], [Kind.EXACT])
	_check(tally.points == 21 and tally.face_points == 37 and tally.value == 296, "positive tally receives exact-risk bonus")
	tally = BlackjackScore.evaluate([_card(10), _card(10), _card(10), _card(8, true)], [Kind.EXACT])
	_check(tally.points == 22 and tally.is_bust() and tally.value == 0, "offset does not save a total still over 21")
	tally = BlackjackScore.evaluate([_card(10), _card(10), _card(10), _card(4, true)], [Kind.EXACT], 26)
	_check(tally.points == 26 and tally.value == 272, "raised limit and exact use the same risk total")

	var game := FlipMatch.new(12)
	var cards: Array[PokerCard] = [_card(8, true), _card(10), _card(10), _card(9), _card(2)]
	for i in cards.size():
		game.slot_cards[i] = cards[i]
		game.flip(i)
		if i == 3:
			_check(game.at_bust_limit(), "in-game exact-limit prompt uses risk")
	_check(game.phase == Phase.ROUND_OVER and game.round_scores == [0] and not game.at_bust_limit(), "subsequent bust banks zero exactly once")


func _test_enchant() -> void:
	var game := _find_offer(Kind.ENCHANT)
	if game == null:
		return
	var card := game.deck.cards[0]
	card.convert_to(PokerCard.Suit.HEARTS)
	var id := card.identity()
	var lookalike := game.deck.cards[13]
	_check(card.face_label() == lookalike.face_label() and card.identity() != lookalike.identity(), "converted lookalikes keep distinct identities")
	var previously_enchanted := game.deck.cards[1]
	previously_enchanted.enchanted = true
	var before := game.deck.draw_pile.duplicate()
	_check(game.choose_reward(Kind.ENCHANT) and game.phase == Phase.SELECTING_FROM_DECK, "pick enchant from pool")
	_check(game.deck.draw_pile == before and game.preview_cards().is_empty(), "deck selection does not draw or reveal")
	_check(not game.confirm_preview(0) and not game.confirm_deck_card(-1), "only a valid deck identity can be selected")
	_check(not game.confirm_deck_card(previously_enchanted.identity()) and game.phase == Phase.SELECTING_FROM_DECK,
			"an enchanted target cannot be enchanted a second time or consume the reward")
	_check(game.confirm_deck_card(id) and not game.confirm_deck_card(id), "enchant and claim once")
	_check(card.enchanted and card.converted and not lookalike.enchanted, "enchant changed only the chosen entity")
	var snapshot := game.deck_snapshot()[0].card
	_check(snapshot != card and snapshot.identity() == id and snapshot.enchanted and snapshot.converted, "read-only snapshot carries both seals and original identity")
	_settle_short(game)
	_advance_with_first_reward(game)
	_settle_short(game)
	game.advance_after_round()
	_check(game.retry_level() and game.deck.card_by_id(id) == card and card.enchanted, "enchant survives level retry")
	_settle_short(game)
	_check(not game.has_next_reward() and game.advance_after_round() and game.phase == Phase.PLAYING, "no farming by retry")
	_check(not FlipMatch.new(5).deck.card_by_id(id).enchanted, "new run clears enchant")


func _test_tear() -> void:
	var game := _find_offer(Kind.TEAR)
	if game == null:
		return
	# 选原本下一张要发的牌。确认后第一张应成为牌堆中的下一张，而不是留下空槽。
	var top := game.deck.draw_pile[-1]
	var replacement := game.deck.draw_pile[-2]
	var size_before := game.deck.remaining()
	_check(game.choose_reward(Kind.TEAR) and game.deck.remaining() == size_before,
			"tear takes place before advance draws")
	_check(game.confirm_deck_card(top.identity()) and game.slot_cards[0] == replacement
			and game.slot_cards.size() == 9, "no drawn zombie or missing table slot")
	_check(game.deck.card_by_id(top.identity()) == null and game.deck_snapshot().size() == 51,
			"tear removes from the roster and its snapshot")
	_settle_short(game)
	_advance_with_first_reward(game)
	_settle_short(game)
	game.advance_after_round()
	_check(game.retry_level() and game.deck.card_by_id(top.identity()) == null and top not in game.slot_cards,
			"tear survives retry and re-deal")
	_check(FlipMatch.new(5).deck.cards.size() == 52, "new run restores the full deck")


func _test_crossing() -> void:
	for seed_value in 100:
		var game := FlipMatch.new(seed_value)
		_settle_winning_fixture(game)
		game.advance_after_round()
		if Kind.ENCHANT not in game.reward_offers():
			continue
		game.choose_reward(Kind.ENCHANT)
		var enchanted := game.deck.cards[0]
		game.confirm_deck_card(enchanted.identity())
		_settle_winning_fixture(game)
		_advance_with_first_reward(game, Kind.TEAR)
		_settle_winning_fixture(game)
		game.advance_after_round()
		if Kind.TEAR not in game.reward_offers():
			continue
		var torn := game.deck.cards[1]
		game.choose_reward(Kind.TEAR)
		_check(game.level_index == 0 and not game.deck.discard_pile.is_empty() and game.preview_cards().is_empty(),
				"cross-stage deck picker does not pre-shuffle or expose preview")
		_check(game.confirm_deck_card(torn.identity()) and game.level_index == 1 and game.round_index == 0,
				"tear then advance to the next stage")
		_check(game.deck.remaining() == 42 and game.deck.discarded() == 0 and torn not in game.slot_cards
				and game.deck.card_by_id(torn.identity()) == null, "cross-stage shuffle uses the 51 remaining entities")
		_check(enchanted.enchanted and enchanted in game.deck.cards, "same enchanted entity survives crossing")
		return
	_check(false, "no cross-stage tear fixture")


func _test_floor_and_pool() -> void:
	var deck := PokerDeck.new()
	deck.setup(23)
	var old := deck.draw_many(9)
	deck.discard_many(old)
	var torn := old[0]
	_check(deck.tear(torn) and torn not in deck.discard_pile, "can tear from discard pile")
	while deck.cards.size() > 9:
		deck.tear(deck.cards.back())
	_check(not deck.can_tear() and not deck.tear(deck.cards.front()), "nine-card floor cannot be crossed")
	deck.discard_many([torn])
	for i in 3:
		var hand := deck.draw_many(9)
		_check(hand.size() == 9 and torn not in hand and hand.all(func(card: PokerCard) -> bool: return card in deck.cards),
				"nine-card roster can repeatedly reshuffle without retired entities")
		deck.discard_many(hand)
	deck.setup(99)
	_check(deck.remaining() == 9 and torn not in deck.draw_pile, "cross-level setup preserves roster")
	var game := FlipMatch.new(42)
	for card in game.deck.cards.duplicate():
		if game.deck.can_tear() and card not in game.slot_cards:
			game.deck.tear(card)
	for card in game.deck.cards:
		card.enchanted = true
	_settle_short(game)
	game.advance_after_round()
	_check(Kind.ENCHANT not in game.reward_offers() and Kind.TEAR not in game.reward_offers()
			and game.reward_offers().size() == 3, "a roster with no legal targets has neither reward")
	# Exhaust the permanent pool too; the original five next-hand actions guarantee three choices.
	var rewards := RoundRewards.new(5)
	for kind: RoundRewards.Kind in RoundRewards.TITLES:
		if not RoundRewards.needs_card(kind):
			rewards.claim(int(kind), kind)
	for node in range(20, 46):
		var offers := rewards.offers_for(node, false, false)
		_check(offers.size() == 3 and offers[0] != offers[1] and offers[0] != offers[2] and offers[1] != offers[2]
				and Kind.ENCHANT not in offers and Kind.TEAR not in offers, "three different candidates at minimum pool")
	rewards.claim(46, Kind.ENCHANT)
	rewards.claim(47, Kind.TEAR)
	var enchant_offered_again := false
	var tear_offered_again := false
	for node in range(48, 74):
		var offers := rewards.offers_for(node)
		enchant_offered_again = enchant_offered_again or Kind.ENCHANT in offers
		tear_offered_again = tear_offered_again or Kind.TEAR in offers
	_check(rewards.offers_for(46).is_empty() and rewards.offers_for(47).is_empty()
			and enchant_offered_again and tear_offered_again, "deck rewards return on later nodes but cannot repeat on claimed nodes")


func _find_offer(kind: RoundRewards.Kind) -> FlipMatch:
	for seed_value in 100:
		var game := FlipMatch.new(seed_value)
		_settle_short(game)
		game.advance_after_round()
		if kind in game.reward_offers():
			return game
	_check(false, "no deterministic fixture for " + RoundRewards.title(kind))
	return null


func _settle_short(game: FlipMatch) -> void:
	_check(game.flip(0) and game.lock_stand() and game.stand(), "stop after a single flip")


func _advance_with_first_reward(game: FlipMatch, skip: RoundRewards.Kind = Kind.NONE) -> void:
	game.advance_after_round()
	for kind in game.reward_offers():
		if kind != skip:
			game.choose_reward(kind)
			break
	if game.phase == Phase.SELECTING_CARD:
		game.confirm_preview(0)
	elif game.phase == Phase.SELECTING_FROM_DECK:
		for entry in game.deck_snapshot():
			if game.confirm_deck_card(entry.card.identity()):
				break


func _settle_winning_fixture(game: FlipMatch) -> void:
	for slot in 5:
		game.slot_cards[slot] = _card(slot + 2)
		game.flip(slot)
	_check(game.lock_stand() and game.stand(), "fixture banks enough to cross the current stage")


func _card(rank: int, enchanted := false) -> PokerCard:
	var card := PokerCard.new(PokerCard.Suit.SPADES, rank)
	card.enchanted = enchanted
	return card


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error("DeckRewardTest: " + message)
