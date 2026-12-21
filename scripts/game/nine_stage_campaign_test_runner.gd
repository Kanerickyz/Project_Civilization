extends SceneTree
## 固定种子使用真实牌堆和奖励流程。读取整手寻找可行解仅用于测试，不代表盲翻通关率。

const SEED := 42
const Phase := FlipMatch.Phase


func _initialize() -> void:
	var targets := PackedInt32Array([90, 120, 162, 174, 186, 198, 210, 222, 234])
	if not _check(LevelCatalog.TARGETS == targets, "nine increasing targets"):
		quit(1)
		return
	var completed := _play_campaign(false)
	var retried := _play_campaign(true)
	if completed and retried:
		print("NINE_STAGE_CAMPAIGN_TEST_OK")
	quit(0 if completed and retried else 1)


func _play_campaign(fail_final: bool) -> bool:
	var game := FlipMatch.new(SEED)
	var scores: Array[int] = []
	var hands := 0
	var choices := 0
	var cross_stage := 0
	var depleted_pool_choices := 0
	if not _check(game.phase == Phase.PREVIEWING and game.reward_offers().is_empty(), "first hand previews without a reward"):
		return false
	for level in 9:
		for hand in 3:
			var last := level == 8 and hand == 2
			var crossing := hand == 2 and not last
			if not _check(game.level_index == level and game.round_index == hand, "deal %d.%d" % [level + 1, hand + 1]):
				return false
			if not _begin_previewed_hand(game):
				return false
			if fail_final and level == 8:
				# 每轮只翻一张（至多 11 点），保证用正常停牌未达标。
				if not _check(game.flip(0) and game.lock_stand() and game.stand(), "settle short final-stage hand"):
					return false
			elif not _stand_best_hand(game):
				return false
			hands += 1
			if hand == 2:
				scores.append(game.level_score())
			if not _check(game.has_next_reward() != last, "reward eligibility after %d.%d" % [level + 1, hand + 1]):
				return false
			if not _check(game.advance_after_round(), "advance"):
				return false
			if last:
				break
			if not _check(game.phase == Phase.CHOOSING_REWARD, "enter exactly one choice screen"):
				return false
			if crossing:
				cross_stage += 1
				if not _check(game.next_level_index() == level + 1 and game.next_round_index() == 0,
						"cross-stage choice points to next opening hand"):
					return false
			choices += 1
			if game.rewards.unlocked().size() == 9:
				depleted_pool_choices += 1
			if not _choose_reward(game):
				return false
	if not _check(hands == 27 and choices == 26 and cross_stage == 8, "27 hands / 26 choices / 8 crossings"):
		return false
	if not _check(depleted_pool_choices > 0, "still got three distinct options after all permanent effects were unlocked"):
		return false
	if not _check(game.phase == Phase.LEVEL_OVER and game.level_won != fail_final
			and game.reward_offers().is_empty() and not game.advance_after_round(), "final result has no reward"):
		return false
	if fail_final:
		return _retry_final_stage(game)
	print("Nine-stage witness scores: ", scores, "; ", depleted_pool_choices, " choices with only one-shot rewards left")
	return _check(not game.retry_level(), "final win cannot be retried")


func _choose_reward(game: FlipMatch) -> bool:
	var offers := game.reward_offers()
	if not _check(offers.size() == 3 and offers[0] != offers[1] and offers[0] != offers[2] and offers[1] != offers[2],
			"three distinct candidates"):
		return false
	var chosen := offers[0]
	for option in offers:
		if not _check(not game.rewards.has(option), "offer excludes already unlocked effects"):
			return false
		if not RoundRewards.needs_card(option):
			chosen = option
	if not _check(game.choose_reward(chosen), "claim offered reward"):
		return false
	if game.phase == Phase.SELECTING_CARD:
		var before := game.preview_cards()
		var remaining := game.deck.remaining()
		if not _check(before.size() == 9, "complete preview"):
			return false
		if not _check(game.confirm_preview(0) and game.deck.remaining() == remaining
				and before.all(func(card: PokerCard) -> bool: return game.slot_cards.count(card) == 1),
				"reward preview deals the same entities without drawing again"):
			return false
	elif game.phase == Phase.SELECTING_FROM_DECK:
		for entry in game.deck_snapshot():
			if game.confirm_deck_card(entry.card.identity()):
				break
	return _check(game.phase == Phase.PREVIEWING and game.reward_offers().is_empty(), "next hand previews after reward")


func _retry_final_stage(game: FlipMatch) -> bool:
	var before := game.rewards.unlocked()
	if not _check(game.retry_level() and not game.retry_level(), "final-stage failure can be retried exactly once"):
		return false
	if not _check(game.level_index == 8 and game.target == 234 and game.level_score() == 0 and game.round_index == 0
			and game.rewards.unlocked() == before, "retry keeps stage and perks, resets hand and score"):
		return false
	for hand in 3:
		if not _begin_previewed_hand(game):
			return false
		if not _stand_best_hand(game):
			return false
		if not _check(not game.has_next_reward() and game.advance_after_round() and game.reward_offers().is_empty(),
				"no duplicate claim at late-stage retry hand %d" % (hand + 1)):
			return false
	return _check(game.phase == Phase.LEVEL_OVER and game.level_won, "clear final stage after retry")


func _begin_previewed_hand(game: FlipMatch) -> bool:
	var snapshot := game.current_hand_snapshot()
	var identities := {}
	for entry in snapshot:
		identities[entry.card.identity()] = true
		if not _check(entry.state == FlipMatch.DeckEntry.State.UNKNOWN, "every new hand starts entirely unflipped"):
			return false
	return _check(game.phase == Phase.PREVIEWING and snapshot.size() == 9 and identities.size() == 9
			and game.slot_cards.all(func(card: PokerCard) -> bool: return identities.has(card.identity()))
			and not game.flip(0) and not game.lock_stand() and not game.sort_hand(RoundRewards.Kind.SORT_RANK)
			and game.begin_play() and game.phase == Phase.PLAYING and not game.begin_play(),
			"new hand previews the nine dealt identities with play locked until begin_play")


func _stand_best_hand(game: FlipMatch) -> bool:
	var best := 0
	var best_slots: Array[int] = []
	var effects := game.rewards.unlocked()
	for mask in range(1, 1 << game.slot_cards.size()):
		var hand: Array[PokerCard] = []
		var slots: Array[int] = []
		for i in game.slot_cards.size():
			if mask & (1 << i):
				var card := game.slot_cards[i]
				# 减点牌先翻，否则最终点数合法的组合也可能中途爆牌。
				if card.enchanted:
					hand.push_front(card)
					slots.push_front(i)
				else:
					hand.append(card)
					slots.append(i)
		var score := BlackjackScore.evaluate(hand, effects, game.bust_limit(), slots).value
		if score > best:
			best = score
			best_slots = slots
	for slot in best_slots:
		if not game.flip(slot):
			return _check(false, "witness flip unexpectedly rejected")
	return _check(game.lock_stand() and game.tally.value == best and game.stand() and game.round_scores[-1] == best,
			"bank witness score via production model")


func _check(condition: bool, message: String) -> bool:
	if not condition:
		push_error("NineStageCampaignTest: " + message)
	return condition
