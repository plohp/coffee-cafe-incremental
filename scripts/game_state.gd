extends Node

signal state_changed
signal cup_brewed(amount: float, is_manual: bool)
signal order_updated
signal order_completed(reward: float)
signal offline_earnings_ready(amount: float, elapsed_seconds: float)
signal roast_performed(beans_gained: int)

const SAVE_PATH := "user://coffee_cafe_save.json"
const AUTOSAVE_INTERVAL := 10.0
const MAX_OFFLINE_SECONDS := 14400.0 # 4 hours
const OFFLINE_EFFICIENCY := 0.5
const PRESTIGE_BASE_COINS := 2500.0
const BEAN_MULTIPLIER_BONUS := 0.20

# Core currencies & stats
var coins: float = 0.0
var total_coins_earned: float = 0.0
var lifetime_coins_earned: float = 0.0
var lifetime_cups_brewed: int = 0
var golden_beans: int = 0
var total_roasts: int = 0

# Barista Flow (active tapping combo meter: 0.0 -> 1.0, grants up to 2.5x tap bonus)
var flow_meter: float = 0.0
var _autosave_timer: float = 0.0
var _auto_cup_accumulator: float = 0.0

# Menu recipes (ordered low -> high tier)
var recipes: Array[Dictionary] = [
	{
		"id": "drip",
		"name": "House Drip",
		"description": "Warm, smooth everyday filter roast.",
		"base_value": 1.0,
		"unlock_cost": 0.0,
		"accent": Color(0.76, 0.52, 0.30),
	},
	{
		"id": "espresso",
		"name": "Double Espresso",
		"description": "Rich crema shot with bold aroma.",
		"base_value": 4.0,
		"unlock_cost": 30.0,
		"accent": Color(0.55, 0.28, 0.14),
	},
	{
		"id": "caramel_latte",
		"name": "Caramel Latte",
		"description": "Velvety steamed milk & salted caramel.",
		"base_value": 14.0,
		"unlock_cost": 160.0,
		"accent": Color(0.87, 0.62, 0.32),
	},
	{
		"id": "matcha_cortado",
		"name": "Matcha Oat Cortado",
		"description": "Ceremonial whisked matcha over oat milk.",
		"base_value": 50.0,
		"unlock_cost": 850.0,
		"accent": Color(0.47, 0.69, 0.38),
	},
	{
		"id": "nitro_cold_brew",
		"name": "Nitro Cold Brew",
		"description": "Silky nitrogen-infused single origin.",
		"base_value": 180.0,
		"unlock_cost": 3600.0,
		"accent": Color(0.32, 0.21, 0.16),
	},
]

var unlocked_recipes: Dictionary = {"drip": true}
var active_recipe_id: String = "drip"

# Cafe upgrades
var upgrades: Array[Dictionary] = [
	{
		"id": "hand_grinder",
		"name": "Burr Grinder",
		"description": "+1 extra cup per tap",
		"type": "tap_cups",
		"effect_per_level": 1.0,
		"base_cost": 10.0,
		"cost_growth": 1.38,
	},
	{
		"id": "auto_dripper",
		"name": "Auto Dripper",
		"description": "+0.8 cups brewed / sec",
		"type": "auto_cups",
		"effect_per_level": 0.8,
		"base_cost": 15.0,
		"cost_growth": 1.18,
	},
	{
		"id": "barista_apprentice",
		"name": "Barista Apprentice",
		"description": "+3.5 cups brewed / sec",
		"type": "auto_cups",
		"effect_per_level": 3.5,
		"base_cost": 95.0,
		"cost_growth": 1.18,
	},
	{
		"id": "dual_boiler",
		"name": "Dual-Boiler Machine",
		"description": "+14 cups brewed / sec",
		"type": "auto_cups",
		"effect_per_level": 14.0,
		"base_cost": 620.0,
		"cost_growth": 1.20,
	},
	{
		"id": "pastry_case",
		"name": "Pastry Display Case",
		"description": "+25% all cafe revenue",
		"type": "multiplier",
		"effect_per_level": 0.25,
		"base_cost": 350.0,
		"cost_growth": 1.65,
	},
	{
		"id": "neighborhood_roastery",
		"name": "Micro Roastery",
		"description": "+60 cups brewed / sec",
		"type": "auto_cups",
		"effect_per_level": 60.0,
		"base_cost": 3800.0,
		"cost_growth": 1.22,
	},
]

var upgrade_levels: Dictionary = {}

# Active customer order (short-term goal loop)
var current_order: Dictionary = {}
var orders_completed: int = 0


func _ready() -> void:
	_init_defaults()
	load_game()
	if current_order.is_empty():
		_generate_next_order()


func _init_defaults() -> void:
	upgrade_levels.clear()
	for u in upgrades:
		upgrade_levels[u["id"]] = 0
	unlocked_recipes = {"drip": true}
	active_recipe_id = "drip"


func _process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	if delta <= 0.0:
		return

	# Decay Barista Flow smoothly
	if flow_meter > 0.0:
		flow_meter = maxf(0.0, flow_meter - delta * 0.22)

	# Auto-brew income
	var cps := get_auto_cups_per_second()
	if cps > 0.0:
		var earned := get_coins_per_second() * delta
		coins += earned
		total_coins_earned += earned
		lifetime_coins_earned += earned

		_auto_cup_accumulator += cps * delta
		if _auto_cup_accumulator >= 1.0:
			var whole_cups := int(_auto_cup_accumulator)
			_auto_cup_accumulator -= float(whole_cups)
			lifetime_cups_brewed += whole_cups
			_advance_order(whole_cups)

	_autosave_timer += delta
	if _autosave_timer >= AUTOSAVE_INTERVAL:
		_autosave_timer = 0.0
		save_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED \
			or what == NOTIFICATION_APPLICATION_FOCUS_OUT \
			or what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()


# --- Economy Calculations ---

func get_active_recipe() -> Dictionary:
	for r in recipes:
		if r["id"] == active_recipe_id:
			return r
	return recipes[0]


func get_recipe_by_id(recipe_id: String) -> Dictionary:
	for r in recipes:
		if r["id"] == recipe_id:
			return r
	return {}


func get_upgrade_by_id(upgrade_id: String) -> Dictionary:
	for u in upgrades:
		if u["id"] == upgrade_id:
			return u
	return {}


func get_upgrade_level(upgrade_id: String) -> int:
	return int(upgrade_levels.get(upgrade_id, 0))


func get_upgrade_cost(upgrade_id: String, count: int = 1) -> float:
	var u := get_upgrade_by_id(upgrade_id)
	if u.is_empty() or count <= 0:
		return 0.0
	var level := get_upgrade_level(upgrade_id)
	var base: float = u["base_cost"]
	var growth: float = u["cost_growth"]
	var total := 0.0
	for i in range(count):
		total += floor(base * pow(growth, float(level + i)))
	return total


func get_max_affordable_upgrade_count(upgrade_id: String) -> int:
	var u := get_upgrade_by_id(upgrade_id)
	if u.is_empty():
		return 0
	var level := get_upgrade_level(upgrade_id)
	var base: float = u["base_cost"]
	var growth: float = u["cost_growth"]
	var remaining := coins
	var count := 0
	while count < 100:
		var next_cost: float = floorf(base * pow(growth, float(level + count)))
		if remaining < next_cost:
			break
		remaining -= next_cost
		count += 1
	return count


func get_global_multiplier() -> float:
	var pastry_level := get_upgrade_level("pastry_case")
	var pastry_mult := 1.0 + float(pastry_level) * 0.25
	var prestige_mult := 1.0 + float(golden_beans) * BEAN_MULTIPLIER_BONUS
	return pastry_mult * prestige_mult


func get_flow_multiplier() -> float:
	# Smoothly scales from 1.0x up to 2.5x at max flow
	return 1.0 + flow_meter * 1.5


func get_cups_per_tap() -> int:
	return 1 + get_upgrade_level("hand_grinder")


func get_cup_value() -> float:
	var recipe := get_active_recipe()
	return float(recipe["base_value"]) * get_global_multiplier()


func get_tap_value() -> float:
	return float(get_cups_per_tap()) * get_cup_value() * get_flow_multiplier()


func get_auto_cups_per_second() -> float:
	var total := 0.0
	for u in upgrades:
		if u["type"] == "auto_cups":
			total += float(get_upgrade_level(u["id"])) * float(u["effect_per_level"])
	return total


func get_coins_per_second() -> float:
	return get_auto_cups_per_second() * get_cup_value()


# --- Player Actions ---

func brew_tap() -> float:
	flow_meter = minf(1.0, flow_meter + 0.085)
	var earned := get_tap_value()
	var cups := get_cups_per_tap()
	coins += earned
	total_coins_earned += earned
	lifetime_coins_earned += earned
	lifetime_cups_brewed += cups
	_advance_order(cups)
	cup_brewed.emit(earned, true)
	state_changed.emit()
	return earned


func buy_upgrade(upgrade_id: String, count: int = 1) -> bool:
	if count <= 0:
		return false
	var cost := get_upgrade_cost(upgrade_id, count)
	if cost <= 0.0 or coins + 0.0001 < cost:
		return false
	coins = maxf(0.0, coins - cost)
	upgrade_levels[upgrade_id] = get_upgrade_level(upgrade_id) + count
	state_changed.emit()
	return true


func is_recipe_unlocked(recipe_id: String) -> bool:
	return bool(unlocked_recipes.get(recipe_id, false))


func unlock_or_select_recipe(recipe_id: String) -> bool:
	var r := get_recipe_by_id(recipe_id)
	if r.is_empty():
		return false
	if is_recipe_unlocked(recipe_id):
		active_recipe_id = recipe_id
		state_changed.emit()
		return true
	var cost: float = r["unlock_cost"]
	if coins + 0.0001 < cost:
		return false
	coins = maxf(0.0, coins - cost)
	unlocked_recipes[recipe_id] = true
	active_recipe_id = recipe_id
	state_changed.emit()
	return true


# --- Customer Orders ---

func _generate_next_order() -> void:
	var customer_names := [
		"Maya", "Theo", "Sora", "Devon", "Priya", "Lukas", "Hana", "Mateo"
	]
	var customer: String = customer_names[orders_completed % customer_names.size()]
	var target_cups := int(round(12.0 * pow(1.35, float(orders_completed))))
	target_cups = clampi(target_cups, 10, 2500)
	var base_reward := maxf(25.0, float(target_cups) * get_cup_value() * 1.8)
	current_order = {
		"customer": customer,
		"target_cups": target_cups,
		"progress_cups": 0,
		"reward": floor(base_reward),
		"ready": false,
	}
	order_updated.emit()


func _advance_order(cups: int) -> void:
	if current_order.is_empty() or bool(current_order.get("ready", false)):
		return
	var progress: int = int(current_order["progress_cups"]) + cups
	var target: int = int(current_order["target_cups"])
	current_order["progress_cups"] = mini(progress, target)
	if int(current_order["progress_cups"]) >= target:
		current_order["ready"] = true
	order_updated.emit()


func claim_order_reward() -> float:
	if current_order.is_empty() or not bool(current_order.get("ready", false)):
		return 0.0
	var reward: float = float(current_order["reward"])
	coins += reward
	total_coins_earned += reward
	lifetime_coins_earned += reward
	orders_completed += 1
	order_completed.emit(reward)
	_generate_next_order()
	state_changed.emit()
	return reward


# --- Prestige / Golden Roast ---

func get_pending_golden_beans() -> int:
	if total_coins_earned < PRESTIGE_BASE_COINS:
		return 0
	return int(floor(sqrt(total_coins_earned / PRESTIGE_BASE_COINS)))


func can_perform_roast() -> bool:
	return get_pending_golden_beans() > 0


func perform_golden_roast() -> int:
	var gained := get_pending_golden_beans()
	if gained <= 0:
		return 0
	golden_beans += gained
	total_roasts += 1
	coins = 0.0
	total_coins_earned = 0.0
	flow_meter = 0.0
	_auto_cup_accumulator = 0.0
	orders_completed = 0
	_init_defaults()
	_generate_next_order()
	save_game()
	roast_performed.emit(gained)
	state_changed.emit()
	return gained


func hard_reset() -> void:
	coins = 0.0
	total_coins_earned = 0.0
	lifetime_coins_earned = 0.0
	lifetime_cups_brewed = 0
	golden_beans = 0
	total_roasts = 0
	flow_meter = 0.0
	_auto_cup_accumulator = 0.0
	orders_completed = 0
	_init_defaults()
	_generate_next_order()
	save_game()
	state_changed.emit()


# --- Persistence ---

func to_save_dict() -> Dictionary:
	return {
		"version": 1,
		"saved_at": Time.get_unix_time_from_system(),
		"coins": coins,
		"total_coins_earned": total_coins_earned,
		"lifetime_coins_earned": lifetime_coins_earned,
		"lifetime_cups_brewed": lifetime_cups_brewed,
		"golden_beans": golden_beans,
		"total_roasts": total_roasts,
		"unlocked_recipes": unlocked_recipes.duplicate(),
		"active_recipe_id": active_recipe_id,
		"upgrade_levels": upgrade_levels.duplicate(),
		"orders_completed": orders_completed,
		"current_order": current_order.duplicate(),
	}


func apply_save_dict(data: Dictionary, now_unix: float = -1.0) -> float:
	_init_defaults()
	coins = float(data.get("coins", 0.0))
	total_coins_earned = float(data.get("total_coins_earned", 0.0))
	lifetime_coins_earned = float(data.get("lifetime_coins_earned", total_coins_earned))
	lifetime_cups_brewed = int(data.get("lifetime_cups_brewed", 0))
	golden_beans = int(data.get("golden_beans", 0))
	total_roasts = int(data.get("total_roasts", 0))
	orders_completed = int(data.get("orders_completed", 0))

	var saved_recipes: Dictionary = data.get("unlocked_recipes", {"drip": true})
	unlocked_recipes = {"drip": true}
	for k in saved_recipes.keys():
		if bool(saved_recipes[k]):
			unlocked_recipes[str(k)] = true

	var saved_active := str(data.get("active_recipe_id", "drip"))
	active_recipe_id = saved_active if is_recipe_unlocked(saved_active) else "drip"

	var saved_levels: Dictionary = data.get("upgrade_levels", {})
	for u in upgrades:
		var uid: String = u["id"]
		upgrade_levels[uid] = int(saved_levels.get(uid, 0))

	var saved_order = data.get("current_order", {})
	if typeof(saved_order) == TYPE_DICTIONARY and not saved_order.is_empty():
		current_order = saved_order.duplicate()
	else:
		_generate_next_order()

	# Offline progress
	var saved_at := float(data.get("saved_at", 0.0))
	var current_time := now_unix if now_unix >= 0.0 else Time.get_unix_time_from_system()
	var offline_earned := 0.0
	if saved_at > 0.0 and current_time > saved_at:
		var elapsed := minf(current_time - saved_at, MAX_OFFLINE_SECONDS)
		var cps := get_coins_per_second()
		if elapsed >= 5.0 and cps > 0.0:
			offline_earned = floor(cps * elapsed * OFFLINE_EFFICIENCY)
			if offline_earned > 0.0:
				coins += offline_earned
				total_coins_earned += offline_earned
				lifetime_coins_earned += offline_earned
				offline_earnings_ready.emit(offline_earned, elapsed)

	state_changed.emit()
	return offline_earned


func save_game(path: String = SAVE_PATH) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(to_save_dict(), "\t"))
	file.close()
	return true


func load_game(path: String = SAVE_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var text := file.get_as_text()
	file.close()
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	apply_save_dict(parsed)
	return true


# --- Formatting Helpers ---

static func format_coins(value: float) -> String:
	return "$" + format_number(value)


static func format_number(value: float) -> String:
	var abs_val := absf(value)
	var prefix := "-" if value < 0.0 else ""
	if abs_val < 1000.0:
		if abs_val < 10.0 and not is_equal_approx(abs_val, round(abs_val)):
			return prefix + "%.1f" % abs_val
		return prefix + str(int(floor(abs_val)))
	var suffixes := ["", "K", "M", "B", "T", "Qa", "Qi"]
	var idx := 0
	var scaled := abs_val
	while scaled >= 1000.0 and idx < suffixes.size() - 1:
		scaled /= 1000.0
		idx += 1
	return prefix + "%.2f%s" % [scaled, suffixes[idx]]
