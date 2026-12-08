extends SceneTree

var _failed: int = 0


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		push_error("FAIL: " + msg)
		print("FAIL: " + msg)
		_failed += 1
	else:
		print("PASS: " + msg)


func _initialize() -> void:
	print("=== Coffee Cafe Incremental Headless Tests ===")

	# 1. NumberFormat tests
	_assert(NumberFormat.format_money(0.0) == "$0", "format_money(0)")
	_assert(NumberFormat.format_money(125.0) == "$125", "format_money(125)")
	_assert(NumberFormat.format_money(1540.0) == "$1.54K", "format_money(1540)")
	_assert(NumberFormat.format_money(2500000.0) == "$2.50M", "format_money(2.5M)")
	_assert(NumberFormat.format_duration(95) == "1m 35s", "format_duration(95)")

	# 2. Load autoloads / state via fresh instance
	var gs_script: Script = load("res://scripts/autoload/game_state.gd")
	var gs: Node = gs_script.new()
	root.add_child(gs)
	gs.hard_reset()

	_assert(is_equal_approx(gs.get_tap_value(), 1.0), "Initial tap value is $1")
	_assert(is_equal_approx(gs.get_income_per_second(), 0.0), "Initial CPS is $0/s")

	# Tap 25 times -> should earn money, complete first order (12 taps), trigger rush (~23 taps)
	for _i in range(25):
		gs.perform_brew_tap(Vector2(200, 200))

	_assert(gs.cups_brewed == 25, "25 taps recorded")
	_assert(gs.order_index >= 1, "First customer order completed")
	_assert(gs.is_rush_active(), "Espresso Rush activated after sustained tapping")
	_assert(gs.money > 40.0, "Earned money from taps + order bonus")

	# Buy Pour-Over Kettle
	var bought: bool = gs.buy_generator("pour_over", 1)
	_assert(bought, "Bought Pour-Over Kettle")
	_assert(int(gs.generators["pour_over"]) == 1, "Owns 1 Pour-Over Kettle")
	_assert(gs.get_income_per_second() > 0.0, "Idle CPS > 0 after buying kettle")

	# Buy Single-Origin Beans upgrade
	gs.money += 100.0
	var upg_bought: bool = gs.buy_upgrade("single_origin")
	_assert(upg_bought, "Bought Single-Origin Beans upgrade")
	_assert(bool(gs.purchased_upgrades.get("single_origin", false)), "Upgrade marked purchased")

	# Prestige test
	gs.run_earned = 40000.0
	_assert(gs.get_pending_golden_beans() == 2, "40K run_earned grants 2 Golden Beans")
	var gained: int = gs.perform_prestige()
	_assert(gained == 2 and gs.golden_beans == 2, "Prestige grants 2 Golden Beans")
	_assert(is_equal_approx(gs.get_prestige_multiplier(), 1.4), "2 Golden Beans = 1.4x multiplier")
	_assert(int(gs.generators["pour_over"]) == 0, "Generators reset on prestige")

	# Save/Load + Offline earnings test
	gs.generators["pour_over"] = 10
	var saved: Dictionary = gs.to_save_dict()
	saved["timestamp"] = int(Time.get_unix_time_from_system()) - 600 # 10 mins ago
	gs.apply_save_dict(saved, true)
	var offline: Dictionary = gs.consume_pending_offline_earnings()
	_assert(float(offline["earnings"]) > 0.0, "Offline earnings calculated for 10 min away")

	# 3. Verify Main scene instantiates cleanly
	var main_packed: PackedScene = load("res://scenes/main.tscn")
	_assert(main_packed != null, "main.tscn loads cleanly")
	if main_packed != null:
		var main_inst: Node = main_packed.instantiate()
		root.add_child(main_inst)
		_assert(main_inst != null, "main.tscn instantiates cleanly")
		main_inst.queue_free()

	gs.hard_reset()
	gs.queue_free()

	if _failed > 0:
		print("=== FAILED: %d test(s) ===" % _failed)
		quit(1)
	else:
		print("=== ALL TESTS PASSED ===")
		quit(0)
