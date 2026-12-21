extends SceneTree

const Kind := RoundRewards.Kind
const Phase := FlipMatch.Phase
const EntryState := FlipMatch.DeckEntry.State

var _failed := false


func _initialize() -> void:
	_test_scoring()
	_test_neighbor_scoring()
	_test_hand_snapshot()
	_test_preview_rewards()
	_test_layout_rng()
	_test_enchant(Kind.ENCHANT)
	_test_enchant(Kind.NEIGHBOR_ENCHANT)
	_test_tear()
	_test_crossing(Kind.ENCHANT)
	_test_crossing(Kind.NEIGHBOR_ENCHANT)
	_test_floor_and_pool()
	_test_two_suit_refill()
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
	_check(game.begin_play(), "fixture leaves preview before flipping")
	var cards: Array[PokerCard] = [_card(8, true), _card(10), _card(10), _card(9), _card(2)]
	for i in cards.size():
		game.slot_cards[i] = cards[i]
		game.flip(i)
		if i == 3:
			_check(game.at_bust_limit(), "in-game exact-limit prompt uses risk")
	_check(game.phase == Phase.ROUND_OVER and game.round_scores == [0] and not game.at_bust_limit(), "subsequent bust banks zero exactly once")


func _test_neighbor_scoring() -> void:
	var cases := [
		[[2], [0], 4], # 其余牌盖着。
		[[2, 4], [0, 0], 12], # 对角。
		[[2, 3], [0, 0], 12], # 不把右侧边缘连到下一行左侧。
		[[1, 5], [0, 0], 8], # 附魔牌本身盖着。
		[[2, 1, 5], [8, 0, 0], 26], # 左邻和下邻同时翻开也只加一次。
		[[5, 2], [4, 8], 14], # 两张附魔牌互相激活，逐牌明细仍按翻开顺序。
	]
	for test in cases:
		var game := FlipMatch.new(12)
		for slot in LevelCatalog.GRID_SIZE:
			game.slot_cards[slot] = _card(4 if slot == 2 else 2)
		game.slot_cards[2].neighbor_enchanted = true
		game.slot_cards[5].neighbor_enchanted = test[0] == [5, 2]
		_check(game.begin_play(), "neighbor fixture begins")
		for slot: int in test[0]:
			_check(game.flip(slot), "neighbor fixture flips slot %d" % slot)
		_check(game.tally.bonus_tenths == 0 and game.round_scores.is_empty(), "neighbor bonus is not applied while flipping")
		_check(game.lock_stand() and game.tally.card_bonuses == test[1] and game.stand()
				and game.round_scores == [test[2]], "neighbor score and bank for revealed slots %s" % [test[0]])

	var sorted := FlipMatch.new(12)
	var layout := [4, 8, 7, 5, 3, 9, 2, 6, 10]
	for slot in layout.size():
		sorted.slot_cards[slot] = _card(layout[slot])
	sorted.slot_cards[0].neighbor_enchanted = true
	sorted.rewards.claim(99, Kind.SORT_RANK)
	_check(sorted.begin_play() and sorted.flip(0) and sorted.flip(4) and sorted.tally.value == 14,
			"before sorting the cards are diagonal")
	_check(sorted.sort_hand(Kind.SORT_RANK) and sorted.flipped_order == [2, 1]
			and sorted.lock_stand() and sorted.tally.card_bonuses == [8, 0]
			and sorted.stand() and sorted.round_scores == [15], "settlement uses current slots after sorting")

	var ace := _card(1, true)
	ace.neighbor_enchanted = true
	ace.convert_to(PokerCard.Suit.HEARTS)
	var cards: Array[PokerCard] = [ace, PokerCard.new(PokerCard.Suit.HEARTS, 1),
		PokerCard.new(PokerCard.Suit.HEARTS, 3), PokerCard.new(PokerCard.Suit.HEARTS, 3)]
	var tally := BlackjackScore.evaluate(cards, [Kind.FLUSH, Kind.PAIR, Kind.TWO_PAIR], 21, [0, 3, 6, 7])
	_check(tally.points == 6 and tally.face_points == 28 and tally.card_points == [11, 11, 3, 3]
			and tally.card_bonuses == [22, 0, 0, 0], "neighbor uses positive soft-ace score without altering risk or ranks")
	_check(BlackjackScore.display_units(tally.base_score_units) == "120.8" and tally.steps.size() == 3
			and BlackjackScore.display_units(tally.score_units) == "326.16" and tally.value == 326,
			"card count and whole-hand multipliers use exact subtotals before final truncation")
	var bust := FlipMatch.new(12)
	bust.slot_cards[0] = _card(8)
	bust.slot_cards[0].neighbor_enchanted = true
	bust.slot_cards[1] = _card(8)
	bust.slot_cards[3] = _card(9)
	_check(bust.begin_play() and bust.flip(0) and bust.flip(1) and bust.flip(3)
			and bust.tally.is_bust() and bust.tally.bonus_tenths == 0 and bust.round_scores == [0]
			and not bust.lock_stand(), "bust automatically banks zero without triggering neighbor score")


func _test_hand_snapshot() -> void:
	var game := FlipMatch.new(42)
	game.rewards.claim(99, Kind.SORT_RANK)
	game.rewards.claim(100, Kind.SORT_SUIT)
	var first: PokerCard
	var second: PokerCard
	for a in game.slot_cards:
		for b in game.slot_cards:
			if a.rank == b.rank and a.identity() < b.identity():
				first = a
				second = b
				break
		if first != null:
			break
	_check(first != null, "seed 42 has repeated ranks")
	if first == null:
		return
	first.convert_to(second.suit)
	first.enchanted = true
	var initial_layout := game.slot_cards.duplicate()
	var cards := _snapshot_cards(game.current_hand_snapshot())
	_check(game.phase == Phase.PREVIEWING and cards.size() == 9 and _ordered_by_face(cards),
			"opening preview is a canonical nine-card list")
	_check(not game.can_flip(0) and not game.flip(0) and not game.can_stand()
			and not game.lock_stand() and not game.stand() and not game.advance_after_round()
			and not game.sort_hand(Kind.SORT_RANK) and not game.sort_hand(Kind.SORT_SUIT)
			and game.slot_cards == initial_layout, "preview blocks all play actions, including unlocked sorts")
	var first_snapshot := _entry_for(game.current_hand_snapshot(), first.identity())
	var second_snapshot := _entry_for(game.current_hand_snapshot(), second.identity())
	_check(first_snapshot != null and second_snapshot != null, "snapshot contains both identities")
	if first_snapshot == null or second_snapshot == null:
		return
	_check(first_snapshot.card.face_label() == second_snapshot.card.face_label()
			and first_snapshot.card != first and second_snapshot.card != second
			and first_snapshot.card.enchanted and first_snapshot.card.converted, "identical faces retain original identity and independent cards")
	first_snapshot.card.enchanted = false
	first_snapshot.card.convert_to(PokerCard.Suit.SPADES)
	first_snapshot.state = EntryState.DISCARDED
	var fresh := _entry_for(game.current_hand_snapshot(), first.identity())
	_check(fresh != null and first.enchanted and first.suit == second.suit and fresh != first_snapshot
			and fresh.card != first_snapshot.card and fresh.state == EntryState.UNKNOWN, "snapshot entries and cards cannot mutate the hand")

	_check(game.begin_play() and not game.begin_play() and game.slot_cards == initial_layout,
			"only preview opens play and the hidden layout is preserved")
	_check(game.flip(game.slot_cards.find(first)) and game.flip(game.slot_cards.find(second)), "reveal both physical lookalikes")
	var tally := game.tally.value
	var before := game.current_hand_snapshot()
	_check(game.sort_hand(Kind.SORT_RANK) and game.slot_cards != initial_layout, "unlocked rank sort arranges the actual board")
	for i in range(1, game.slot_cards.size()):
		_check(game.slot_cards[i - 1].rank <= game.slot_cards[i].rank, "rank sort is ascending")
	_check(game.sort_hand(Kind.SORT_SUIT), "unlocked suit sort arranges the actual board")
	for i in range(1, game.slot_cards.size()):
		_check(game.slot_cards[i - 1].suit <= game.slot_cards[i].suit, "suit sort groups spades before hearts")
	_check(game.slot_cards[game.flipped_order[0]] == first and game.slot_cards[game.flipped_order[1]] == second
			and game.tally.value == tally and game.slot_face_up.count(1) == 2, "sort preserves reveal history and score")
	_check(_entry_data(game.current_hand_snapshot()) == _entry_data(before), "both sorts leave the non-positional snapshot unchanged")
	_check(game.lock_stand() and not game.sort_hand(Kind.SORT_RANK) and not game.begin_play() and game.stand(),
			"settling and settled hands cannot be opened, sorted or scored again")
	var after := game.current_hand_snapshot()
	_check(game.phase == Phase.ROUND_OVER and _entry_data(after) == _entry_data(before)
			and game.deck.discarded() == 9, "round-over hand preserves seen states even though the roster sees discards")
	_check(after.filter(func(entry: FlipMatch.DeckEntry) -> bool: return entry.state == EntryState.REVEALED).size() == 2,
			"only the two flipped lookalikes count as seen")


func _test_preview_rewards() -> void:
	for kind: RoundRewards.Kind in [Kind.MARK, Kind.HEARTS]:
		var game := _find_offer(kind)
		if game == null:
			continue
		_check(game.preview_cards().is_empty() and not game.begin_play(), "reward pick must precede its next-hand preview")
		var remaining := game.deck.remaining()
		var expected := game.deck.draw_pile.slice(remaining - 9)
		_check(game.choose_reward(kind) and game.phase == Phase.SELECTING_CARD, "choose next-hand reward")
		var offered := game.preview_cards()
		_check(offered.size() == 9 and _ordered_by_face(offered)
				and expected.all(func(card: PokerCard) -> bool: return offered.count(card) == 1)
				and game.deck.remaining() == remaining - 9, "reward selects the actual next nine in canonical face order")
		_check(not game.confirm_preview(-1) and not game.confirm_preview(9) and not game.begin_play()
				and not game.flip(0) and not game.advance_after_round(), "reward preview accepts only valid selection")
		var index := 0
		if kind == Kind.HEARTS:
			while index < offered.size() and offered[index].suit == PokerCard.Suit.HEARTS:
				index += 1
		_check(index >= 0 and index < offered.size(), "reward fixture has a valid target")
		if index < 0 or index >= offered.size():
			continue
		var chosen := offered[index]
		_check(game.confirm_preview(index) and not game.confirm_preview(index) and game.phase == Phase.PREVIEWING,
				"confirm reward exactly once; normal preview still blocks play")
		var snapshot := game.current_hand_snapshot()
		_check(game.slot_cards != offered and game.slot_cards.size() == 9
				and offered.all(func(card: PokerCard) -> bool: return game.slot_cards.count(card) == 1)
				and game.deck.remaining() == remaining - 9, "layout shifts the same nine entities without another draw")
		_check(_ordered_by_face(_snapshot_cards(snapshot)) and game.slot_face_up.count(1) == 0,
				"normal preview uses current faces without revealing slots")
		if kind == Kind.MARK:
			_check(game.marked_card == chosen and _entry_data(snapshot) == _card_data(offered),
					"mark binds to the chosen entity; both previews list the same unflipped nine")
			game.rewards.claim(99, Kind.SORT_RANK)
			_check(game.begin_play() and game.sort_hand(Kind.SORT_RANK) and game.marked_card == chosen and chosen in game.slot_cards,
					"mark follows the original entity through a player sort")
			_check(game.flip(0) and game.lock_stand() and game.stand(), "settle the marked hand")
			_advance_with_first_reward(game, Kind.MARK)
			_check(game.marked_card == null, "mark clears when the next hand begins")
		else:
			var entry := _entry_for(snapshot, chosen.identity())
			_check(entry != null and chosen.converted and chosen.suit == PokerCard.Suit.HEARTS and entry.card.converted
					and entry.card.suit == PokerCard.Suit.HEARTS, "conversion immediately appears in the normal preview of the same hand")


func _test_layout_rng() -> void:
	const SEED := 42
	var game := FlipMatch.new(SEED)
	var twin := FlipMatch.new(SEED)
	var reference := PokerDeck.new()
	reference.setup(SEED)
	var draw_order := reference.draw_many(9)
	var first_layout := _card_data(game.slot_cards)
	_check(_card_data(twin.slot_cards) == first_layout and _card_data(draw_order) != first_layout
			and _card_data(game.deck.draw_pile) == _card_data(reference.draw_pile), "slot RNG is deterministic without advancing the deck RNG")
	for i in 3:
		_check(_card_data(twin.slot_cards) == _card_data(game.slot_cards), "same seed and actions reproduce each layout")
		_settle_short(game)
		_settle_short(twin)
		if i == 0:
			_check(_card_data(game.deck.discard_pile) == _card_data(draw_order), "layout permutation never affects future deck reshuffles")
		_check(game.advance_after_round() and twin.advance_after_round() and game.reward_offers() == twin.reward_offers(),
				"same-seed reward stream stays reproducible while dealing new layouts")
		_choose_first_reward(game, Kind.TEAR)
		_choose_first_reward(twin, Kind.TEAR)
	_check(game.retry_level() and twin.retry_level() and game.phase == Phase.PREVIEWING
			and not game.flip(0) and not game.sort_hand(Kind.SORT_RANK), "retry issues another locked preview")
	var retry_layout := _card_data(game.slot_cards)
	_check(retry_layout == _card_data(twin.slot_cards) and retry_layout != first_layout
			and draw_order.all(func(card: PokerCard) -> bool: return game.deck.card_by_id(card.identity()) in game.slot_cards),
			"retry reproduces across runs, drawing the same nine but independently reshuffling slots")


func _test_enchant(kind: RoundRewards.Kind) -> void:
	var game := _find_offer(kind)
	if game == null:
		return
	var card := game.deck.cards[0]
	card.convert_to(PokerCard.Suit.HEARTS)
	var id := card.identity()
	var lookalike := game.deck.cards[13]
	_check(card.face_label() == lookalike.face_label() and card.identity() != lookalike.identity(), "converted lookalikes keep distinct identities")
	var previously_enchanted := game.deck.cards[1]
	if kind == Kind.NEIGHBOR_ENCHANT:
		card.enchanted = true
		previously_enchanted.neighbor_enchanted = true
	else:
		card.neighbor_enchanted = true
		previously_enchanted.enchanted = true
	var before := game.deck.draw_pile.duplicate()
	_check(game.choose_reward(kind) and game.phase == Phase.SELECTING_FROM_DECK, "pick enchant from pool")
	_check(game.deck.draw_pile == before and game.preview_cards().is_empty(), "deck selection does not draw or reveal")
	_check(not game.confirm_preview(0) and not game.confirm_deck_card(-1), "only a valid deck identity can be selected")
	_check(not game.confirm_deck_card(previously_enchanted.identity()) and game.phase == Phase.SELECTING_FROM_DECK,
			"an enchanted target cannot be enchanted a second time or consume the reward")
	_check(game.confirm_deck_card(id) and not game.confirm_deck_card(id), "enchant and claim once")
	_check(card.enchanted and card.neighbor_enchanted and card.converted
			and not lookalike.enchanted and not lookalike.neighbor_enchanted, "all effects coexist on just the selected identity")
	var snapshot := game.deck_snapshot()[0].card
	_check(snapshot != card and snapshot.identity() == id and snapshot.enchanted
			and snapshot.neighbor_enchanted and snapshot.converted, "snapshot carries all three seals and original identity")
	_settle_short(game)
	_advance_with_first_reward(game, Kind.TEAR)
	_settle_short(game)
	game.advance_after_round()
	_check(game.retry_level() and game.deck.card_by_id(id) == card
			and card.enchanted and card.neighbor_enchanted, "both enchantments survive level retry")
	_settle_short(game)
	_check(not game.has_next_reward() and game.advance_after_round() and game.phase == Phase.PREVIEWING, "no farming by retry")
	var fresh := FlipMatch.new(5).deck.card_by_id(id)
	_check(not fresh.enchanted and not fresh.neighbor_enchanted and not fresh.converted, "new run clears the three effects")


func _test_tear() -> void:
	var game := _find_offer(Kind.TEAR)
	if game == null:
		return
	# 撕掉原本下一张要抽的牌，补位牌要在同一手中出现，但不固定落在首格。
	var top := game.deck.draw_pile[-1]
	top.neighbor_enchanted = true
	var size_before := game.deck.remaining()
	var replacement := game.deck.draw_pile[size_before - 10]
	_check(game.choose_reward(Kind.TEAR) and game.deck.remaining() == size_before,
			"tear takes place before advance draws")
	_check(game.confirm_deck_card(top.identity()) and game.phase == Phase.PREVIEWING
			and replacement in game.slot_cards and top not in game.slot_cards
			and game.slot_cards.size() == 9 and game.deck.remaining() == size_before - 10, "no drawn zombie, extra draw or missing table slot")
	_check(game.deck.card_by_id(top.identity()) == null and game.deck_snapshot().size() == 25,
			"tear removes from the roster and its snapshot")
	_settle_short(game)
	_advance_with_first_reward(game)
	_settle_short(game)
	game.advance_after_round()
	_check(game.retry_level() and game.deck.card_by_id(top.identity()) == null and top not in game.slot_cards,
			"tear survives retry and re-deal")
	_check(FlipMatch.new(5).deck.cards.size() == 26, "new run restores the full two-suit deck")


func _test_crossing(kind: RoundRewards.Kind) -> void:
	for seed_value in 100:
		var game := FlipMatch.new(seed_value)
		_settle_winning_fixture(game)
		game.advance_after_round()
		if kind not in game.reward_offers():
			continue
		game.choose_reward(kind)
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
		_check(game.confirm_deck_card(torn.identity()) and game.phase == Phase.PREVIEWING
				and game.level_index == 1 and game.round_index == 0,
				"tear then advance to the next stage")
		_check(game.deck.remaining() == 16 and game.deck.discarded() == 0 and torn not in game.slot_cards
				and game.deck.card_by_id(torn.identity()) == null, "cross-stage shuffle uses the 25 remaining entities")
		_check(not RoundRewards.has_deck_target(kind, enchanted) and enchanted in game.deck.cards,
				"same enchanted entity survives crossing")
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
		card.neighbor_enchanted = true
	_settle_short(game)
	game.advance_after_round()
	_check(Kind.ENCHANT not in game.reward_offers() and Kind.TEAR not in game.reward_offers()
			and Kind.NEIGHBOR_ENCHANT not in game.reward_offers()
			and game.reward_offers().size() == 3, "a roster with no legal targets has neither reward")
	# 强化全领完、牌库动作都不可用时，三种预览动作都必须留下。
	var rewards := RoundRewards.new(5)
	for kind: RoundRewards.Kind in RoundRewards.TITLES:
		if not RoundRewards.needs_card(kind):
			rewards.claim(int(kind), kind)
	for node in range(20, 46):
		var offers := rewards.offers_for(node, false, false, false)
		_check(offers.size() == 3 and Kind.MARK in offers and Kind.SPADES in offers and Kind.HEARTS in offers,
				"exactly the three preview rewards at minimum pool")
	rewards.claim(46, Kind.ENCHANT)
	rewards.claim(47, Kind.TEAR)
	rewards.claim(74, Kind.NEIGHBOR_ENCHANT)
	var enchant_offered_again := false
	var tear_offered_again := false
	var neighbor_offered_again := false
	for node in range(48, 74):
		var offers := rewards.offers_for(node)
		enchant_offered_again = enchant_offered_again or Kind.ENCHANT in offers
		tear_offered_again = tear_offered_again or Kind.TEAR in offers
		neighbor_offered_again = neighbor_offered_again or Kind.NEIGHBOR_ENCHANT in offers
	_check(rewards.offers_for(46).is_empty() and rewards.offers_for(47).is_empty()
			and rewards.offers_for(74).is_empty() and enchant_offered_again and tear_offered_again and neighbor_offered_again,
			"deck rewards return on later nodes but cannot repeat on claimed nodes")


func _test_two_suit_refill() -> void:
	var full := FlipMatch.new(42)
	_check(full.deck.cards.size() == 26, "new roster has 26 cards")
	for id in 26:
		var card := full.deck.card_by_id(id)
		_check(card != null and card.rank == id % 13 + 1 and int(card.suit) == floori(id / 13.0),
				"exactly the thirteen ranks of each supported suit")
	full.rewards.claim(0, Kind.MARK)
	full.rewards.claim(1, Kind.MARK)
	for round_index in 3:
		_check(full.deck.remaining() == [17, 8, 17][round_index]
				and full.deck.discarded() == [0, 9, 0][round_index], "third hand shuffles the discard into the eight-card remainder")
		_check_deal_partition(full)
		_settle_short(full)
		full.advance_after_round()

	var floor_game := FlipMatch.new(42)
	var retired: Array[PokerCard] = []
	for card in floor_game.deck.cards.duplicate():
		if card not in floor_game.slot_cards and floor_game.deck.tear(card):
			retired.append(card)
		else:
			card.enchanted = true
			card.neighbor_enchanted = true
			card.convert_to(PokerCard.Suit.HEARTS)
	_check(retired.size() == 17 and floor_game.deck.cards.size() == 9, "first hand remains intact at the nine-card floor")
	for kind: RoundRewards.Kind in RoundRewards.TITLES:
		if not RoundRewards.needs_card(kind):
			floor_game.rewards.claim(900 + int(kind), kind)
	for round_index in 3:
		_check_deal_partition(floor_game)
		_check(floor_game.begin_play(), "floor fixture begins a real hand")
		for slot in LevelCatalog.GRID_SIZE:
			_check(floor_game.flip(slot), "reveal each of the nine surviving cards")
		_check(floor_game.lock_stand() and floor_game.stand() and floor_game.advance_after_round(),
				"floor fixture clears with actual deck cards")
		var offers := floor_game.reward_offers()
		_check(offers.size() == 3 and Kind.MARK in offers and Kind.SPADES in offers and Kind.HEARTS in offers,
				"no eligible deck actions but three distinct preview actions always offered")
		_check(floor_game.deck.remaining() == 0 and floor_game.deck.discarded() == 9, "all nine eligible cards await redraw")
		var choice := Kind.HEARTS if round_index == 0 else (Kind.MARK if round_index == 1 else Kind.SPADES)
		_check(floor_game.choose_reward(choice), "each remaining preview option is selectable")
		var preview := floor_game.preview_cards()
		_check(preview.size() == 9 and floor_game.confirm_preview(0)
				and preview.all(func(card: PokerCard) -> bool: return floor_game.slot_cards.count(card) == 1)
				and floor_game.deck.remaining() == 0, "redraw exposes and deals exactly the same nine unique cards")
	_check(floor_game.level_index == 1 and floor_game.round_index == 0
			and floor_game.deck.cards.all(func(card: PokerCard) -> bool: return card.enchanted and card.neighbor_enchanted and card.converted),
			"crossing keeps all three effects at the nine-card floor")
	for round_index in 3:
		_check_deal_partition(floor_game)
		_settle_short(floor_game)
		_advance_with_first_reward(floor_game)
	_check(floor_game.retry_level(), "next level fails with three single-card scores and can be retried")
	_check_deal_partition(floor_game)
	_check(retired.all(func(card: PokerCard) -> bool: return floor_game.deck.card_by_id(card.identity()) == null),
			"torn identities never return after refills, crossing or retry")
	_settle_short(floor_game)
	_check(not floor_game.has_next_reward() and floor_game.advance_after_round() and floor_game.phase == Phase.PREVIEWING,
			"floor retry preserves claimed reward nodes")
	_check_deal_partition(floor_game)


func _check_deal_partition(game: FlipMatch) -> void:
	var union := game.slot_cards + game.deck.draw_pile + game.deck.discard_pile
	var seen := {}
	var valid_cards := true
	for card: PokerCard in union:
		seen[card.identity()] = true
		valid_cards = valid_cards and card in game.deck.cards and card.suit in PokerCard.Suit.values()
	_check(game.phase == Phase.PREVIEWING and game.slot_cards.size() == 9 and game.slot_face_up.count(1) == 0
			and seen.size() == union.size() and union.size() == game.deck.cards.size() and valid_cards,
			"dealt slots, draw and discard partition the surviving two-suit roster exactly once")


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
	_check(game.begin_play() and game.flip(0) and game.lock_stand() and game.stand(), "preview then stop after a single flip")


func _advance_with_first_reward(game: FlipMatch, skip: RoundRewards.Kind = Kind.NONE) -> void:
	game.advance_after_round()
	_choose_first_reward(game, skip)


func _choose_first_reward(game: FlipMatch, skip: RoundRewards.Kind) -> void:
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
	_check(game.begin_play(), "fixture leaves preview before flipping")
	for slot in 5:
		game.slot_cards[slot] = _card(slot + 2)
		game.flip(slot)
	_check(game.lock_stand() and game.stand(), "fixture banks enough to cross the current stage")


func _ordered_by_face(cards: Array[PokerCard]) -> bool:
	var last := -1
	for card in cards:
		var key := card.rank * 1000 + card.suit * 100 + card.identity()
		if key <= last:
			return false
		last = key
	return true


func _snapshot_cards(entries: Array[FlipMatch.DeckEntry]) -> Array[PokerCard]:
	var cards: Array[PokerCard] = []
	for entry in entries:
		cards.append(entry.card)
	return cards


func _entry_for(entries: Array[FlipMatch.DeckEntry], id: int) -> FlipMatch.DeckEntry:
	for entry in entries:
		if entry.card.identity() == id:
			return entry
	return null


func _card_data(cards: Array[PokerCard]) -> Array:
	return cards.map(func(card: PokerCard) -> Array:
		return [card.identity(), card.suit, card.enchanted, card.converted, EntryState.UNKNOWN]
	)


func _entry_data(entries: Array[FlipMatch.DeckEntry]) -> Array:
	return entries.map(func(entry: FlipMatch.DeckEntry) -> Array:
		var card := entry.card
		return [card.identity(), card.suit, card.enchanted, card.converted, entry.state]
	)


func _card(rank: int, enchanted := false) -> PokerCard:
	var card := PokerCard.new(PokerCard.Suit.SPADES, rank)
	card.enchanted = enchanted
	return card


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error("DeckRewardTest: " + message)
