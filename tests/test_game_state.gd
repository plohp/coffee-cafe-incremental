extends SceneTree

const GameStateScript := preload("res://scripts/game_state.gd")

var _failures: int = 0


func _assert_true(cond: bool, msg: String) -> void:
	if not cond:
		push_error("ASSERT FAILED: " + msg)
		_failures += 1
	else:
		print("  PASS: " + msg)


func _initialize() -> void:
	print("Running Coffee Cafe Incremental unit tests...")

	var gs := GameStateScript.new()
	gs._init_defaults()
	gs._generate_next_order()

	# 1. Tap brewing & Barista Flow multiplier
	var first_tap := gs.brew_tap()
	_assert_true(first_tap > 1.0, "First brew tap earns > $1 with flow boost")
	var second_tap := gs.brew_tap()
	_assert_true(second_tap > first_tap, "Consecutive tap earns more as Barista Flow rises")
	_assert_true(gs.lifetime_cups_brewed == 2, "Lifetime cups tracks manual brews")

	# 2. Buying upgrades & cost scaling
	gs.coins = 50.0
	var cost1 := gs.get_upgrade_cost("hand_grinder", 1)
	_assert_true(gs.buy_upgrade("hand_grinder", 1), "Can buy Hand Grinder upgrade")
	_assert_true(gs.get_upgrade_level("hand_grinder") == 1, "Hand Grinder level incremented")
	_assert_true(gs.get_cups_per_tap() == 2, "Cups per tap increased to 2")
	var cost2 := gs.get_upgrade_cost("hand_grinder", 1)
	_assert_true(cost2 > cost1, "Upgrade cost scales up after purchase")

	# 3. Idle income tick
	gs.coins = 100.0
	_assert_true(gs.buy_upgrade("auto_dripper", 2), "Can bulk buy 2 Auto Drippers")
	var before_tick := gs.coins
	gs.tick(2.0)
	_assert_true(gs.coins > before_tick, "Idle tick generates coins from Auto Dripper")

	# 4. Unlocking higher recipe increases cup value
	var drip_val := gs.get_cup_value()
	gs.coins = 50.0
	_assert_true(gs.unlock_or_select_recipe("espresso"), "Can unlock Double Espresso")
	_assert_true(gs.active_recipe_id == "espresso", "Double Espresso becomes active recipe")
	_assert_true(gs.get_cup_value() > drip_val * 3.0, "Espresso significantly increases cup value")

	# 5. Customer order completion & claiming
	var target: int = int(gs.current_order["target_cups"])
	gs._advance_order(target)
	_assert_true(bool(gs.current_order["ready"]), "Order becomes ready once target cups brewed")
	var coins_pre_claim := gs.coins
	var reward := gs.claim_order_reward()
	_assert_true(reward > 0.0 and gs.coins > coins_pre_claim, "Claiming order grants coin reward")
	_assert_true(gs.orders_completed == 1, "Orders completed counter increments")

	# 6. Prestige / Golden Roast
	gs.total_coins_earned = 10000.0
	var pending := gs.get_pending_golden_beans()
	_assert_true(pending == 2, "Pending Golden Beans calculates floor(sqrt(10000/2500)) == 2")
	var gained := gs.perform_golden_roast()
	_assert_true(gained == 2 and gs.golden_beans == 2, "Golden Roast awards pending beans")
	_assert_true(is_equal_approx(gs.coins, 0.0), "Golden Roast resets run coins")
	_assert_true(gs.get_global_multiplier() > 1.39, "Golden Beans permanently boost multiplier")

	# 7. Save/load & offline earnings
	gs.coins = 200.0
	gs.buy_upgrade("barista_apprentice", 1)
	var saved := gs.to_save_dict()
	saved["saved_at"] = 1000.0
	var gs2 := GameStateScript.new()
	var offline := gs2.apply_save_dict(saved, 1600.0) # 10 minutes later
	_assert_true(offline > 0.0, "Offline earnings granted when returning after 10 minutes")
	_assert_true(gs2.golden_beans == 2, "Golden Beans restored from save dictionary")

	# 8. Number formatting
	_assert_true(GameStateScript.format_coins(1250.0) == "$1.25K", "Formats thousands cleanly")
	_assert_true(GameStateScript.format_coins(2500000.0) == "$2.50M", "Formats millions cleanly")

	gs.free()
	gs2.free()

	if _failures > 0:
		printerr("FAILED: %d assertion(s) failed." % _failures)
		quit(1)
	else:
		print("ALL TESTS PASSED!")
		quit(0)
