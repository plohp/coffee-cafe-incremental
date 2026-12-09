extends Node

signal money_changed(new_amount: float)
signal stock_changed(item_id: String, new_count: int)
signal upgrade_purchased(upgrade_id: String, new_level: int)
signal weather_changed(weather_id: String)
signal sale_completed(item_id: String, payout: float, is_crit: bool, world_pos: Vector2)
signal state_reset()

const SAVE_PATH: String = "user://cafe_incremental_save.json"
const WEATHER_CYCLE_SECONDS: float = 45.0
const AUTO_SAVE_SECONDS: float = 15.0

const WEATHER_INFO: Dictionary = {
	"sunny": {
		"label": "Sunny Morning",
		"desc": "Balanced cafe flow. Warm vibes all around.",
		"price_mult": 1.0,
		"spawn_mult": 1.0,
		"color": Color(0.95, 0.80, 0.42),
	},
	"rainy": {
		"label": "Cozy Rain",
		"desc": "+30% drink value & tips as guests linger indoors.",
		"price_mult": 1.30,
		"spawn_mult": 0.90,
		"color": Color(0.49, 0.72, 0.90),
	},
	"rush": {
		"label": "Morning Rush",
		"desc": "Customers arrive 1.75x faster!",
		"price_mult": 1.05,
		"spawn_mult": 1.75,
		"color": Color(0.92, 0.50, 0.36),
	},
}

var money: float = 0.0
var total_earned: float = 0.0
var cups_sold: int = 0
var weather: String = "sunny"

var menu_items: Dictionary = {} # item_id -> MenuItemData
var stock: Dictionary = {} # item_id -> int
var upgrades: Dictionary = {} # upgrade_id -> UpgradeData
var upgrade_levels: Dictionary = {} # upgrade_id -> int

var _weather_timer: float = 0.0
var _autosave_timer: float = 0.0


func _ready() -> void:
	_register_menu_items()
	_register_upgrades()
	_init_empty_state()
	load_game()


func _process(delta: float) -> void:
	_weather_timer += delta
	if _weather_timer >= WEATHER_CYCLE_SECONDS:
		_weather_timer = 0.0
		_advance_weather()

	_autosave_timer += delta
	if _autosave_timer >= AUTO_SAVE_SECONDS:
		_autosave_timer = 0.0
		save_game()


func _register_menu_items() -> void:
	menu_items.clear()

	var drip := MenuItemData.new()
	drip.id = "drip"
	drip.display_name = "Drip Coffee"
	drip.base_price = 4.0
	drip.brew_time = 2.6
	drip.cup_color = Color(0.38, 0.22, 0.13)
	drip.accent_color = Color(0.92, 0.84, 0.72)
	drip.unlocked_by_default = true
	menu_items[drip.id] = drip

	var latte := MenuItemData.new()
	latte.id = "latte"
	latte.display_name = "Caramel Latte"
	latte.base_price = 9.0
	latte.brew_time = 3.6
	latte.cup_color = Color(0.76, 0.55, 0.35)
	latte.accent_color = Color(0.98, 0.94, 0.88)
	latte.unlocked_by_default = false
	menu_items[latte.id] = latte

	var matcha := MenuItemData.new()
	matcha.id = "matcha"
	matcha.display_name = "Matcha Latte"
	matcha.base_price = 18.0
	matcha.brew_time = 4.4
	matcha.cup_color = Color(0.45, 0.67, 0.42)
	matcha.accent_color = Color(0.94, 0.96, 0.86)
	matcha.unlocked_by_default = false
	menu_items[matcha.id] = matcha


func _register_upgrades() -> void:
	upgrades.clear()

	# Root node (center)
	_add_upgrade(
		"faster_pour",
		"Faster Pour",
		"+35% base brewing speed across all drink stations.",
		8.0, 1.7, 5,
		PackedStringArray(),
		Vector2(0, 0),
		"brew_speed", 0.35, "",
		Color(0.86, 0.58, 0.32)
	)

	# Left Branch: Brewing & Menu Unlocks
	_add_upgrade(
		"hover_focus",
		"Barista Focus",
		"+45% extra speed when hovering over any station.",
		14.0, 1.75, 5,
		PackedStringArray(["faster_pour"]),
		Vector2(-240, -110),
		"hover_power", 0.45, "",
		Color(0.95, 0.72, 0.32)
	)

	_add_upgrade(
		"auto_barista",
		"Hire Junior Barista",
		"Automatically brews drinks at +40% speed per level even when not hovering.",
		30.0, 2.1, 3,
		PackedStringArray(["hover_focus"]),
		Vector2(-480, -110),
		"auto_barista", 0.40, "",
		Color(0.95, 0.72, 0.32)
	)

	_add_upgrade(
		"unlock_latte",
		"Espresso Machine",
		"Unlocks the Espresso Machine to brew Caramel Lattes ($9 base).",
		45.0, 1.0, 1,
		PackedStringArray(["faster_pour"]),
		Vector2(-240, 90),
		"unlock_item", 1.0, "latte",
		Color(0.76, 0.55, 0.35)
	)

	_add_upgrade(
		"unlock_matcha",
		"Matcha Whisk Bar",
		"Unlocks the Matcha Bar to craft Matcha Lattes ($18 base).",
		160.0, 1.0, 1,
		PackedStringArray(["unlock_latte"]),
		Vector2(-480, 90),
		"unlock_item", 1.0, "matcha",
		Color(0.45, 0.67, 0.42)
	)

	# Top Branch: Quality, Capacity & Tips
	_add_upgrade(
		"better_beans",
		"Single-Origin Beans",
		"+30% sell price for every drink on the menu.",
		12.0, 1.75, 5,
		PackedStringArray(["faster_pour"]),
		Vector2(0, -170),
		"price_mult", 0.30, "",
		Color(0.84, 0.46, 0.36)
	)

	_add_upgrade(
		"latte_art",
		"Latte Art Mastery",
		"+12% chance per level for a 2x Crit Tip on every sale.",
		35.0, 1.9, 4,
		PackedStringArray(["better_beans"]),
		Vector2(0, -330),
		"crit_chance", 0.12, "",
		Color(0.94, 0.75, 0.30)
	)

	_add_upgrade(
		"bigger_counter",
		"Wider Pickup Counter",
		"+3 cup storage capacity on the pickup bar per level.",
		16.0, 1.85, 4,
		PackedStringArray(["faster_pour"]),
		Vector2(0, 170),
		"shelf_cap", 3.0, "",
		Color(0.65, 0.52, 0.40)
	)

	# Right Branch: Service, Staff & Customers
	_add_upgrade(
		"quick_register",
		"Quick Checkout",
		"+40% faster register checkout speed.",
		10.0, 1.7, 5,
		PackedStringArray(["faster_pour"]),
		Vector2(240, -90),
		"register_speed", 0.40, "",
		Color(0.46, 0.70, 0.80)
	)

	_add_upgrade(
		"auto_cashier",
		"Hire Cashier",
		"Automatically rings up customers at +45% speed per level.",
		38.0, 2.1, 3,
		PackedStringArray(["quick_register"]),
		Vector2(480, -90),
		"auto_cashier", 0.45, "",
		Color(0.46, 0.70, 0.80)
	)

	_add_upgrade(
		"cozy_decor",
		"Cozy Plants & Lo-Fi",
		"Customers arrive 20% faster and max queue grows by +1.",
		22.0, 1.8, 4,
		PackedStringArray(["faster_pour"]),
		Vector2(240, 100),
		"customer_flow", 0.20, "",
		Color(0.55, 0.76, 0.52)
	)

	_add_upgrade(
		"vip_marketing",
		"Local Coffee Bloggers",
		"Attracts Coffee Critics who pay 2x price for their favorite drink!",
		85.0, 1.0, 1,
		PackedStringArray(["cozy_decor"]),
		Vector2(480, 100),
		"unlock_critics", 1.0, "",
		Color(0.82, 0.50, 0.78)
	)


func _add_upgrade(
	id: String,
	title: String,
	description: String,
	base_cost: float,
	cost_growth: float,
	max_level: int,
	requires: PackedStringArray,
	tree_pos: Vector2,
	effect_type: String,
	effect_value: float,
	target_id: String,
	accent_color: Color
) -> void:
	var upg := UpgradeData.new()
	upg.id = id
	upg.title = title
	upg.description = description
	upg.base_cost = base_cost
	upg.cost_growth = cost_growth
	upg.max_level = max_level
	upg.requires = requires
	upg.tree_pos = tree_pos
	upg.effect_type = effect_type
	upg.effect_value = effect_value
	upg.target_id = target_id
	upg.accent_color = accent_color
	upgrades[id] = upg


func _init_empty_state() -> void:
	money = 0.0
	total_earned = 0.0
	cups_sold = 0
	weather = "sunny"
	_weather_timer = 0.0

	stock.clear()
	for item_id in menu_items.keys():
		stock[item_id] = 0

	upgrade_levels.clear()
	for upg_id in upgrades.keys():
		upgrade_levels[upg_id] = 0


func _advance_weather() -> void:
	var order: Array[String] = ["sunny", "rainy", "rush"]
	var idx: int = order.find(weather)
	weather = order[(idx + 1) % order.size()]
	weather_changed.emit(weather)


# --- Currency & Stock ---

func add_money(amount: float) -> void:
	money += amount
	total_earned += amount
	money_changed.emit(money)


func spend_money(amount: float) -> bool:
	if money + 0.001 < amount:
		return false
	money = maxf(0.0, money - amount)
	money_changed.emit(money)
	return true


func get_total_stock() -> int:
	var total: int = 0
	for count in stock.values():
		total += int(count)
	return total


func get_item_stock(item_id: String) -> int:
	return int(stock.get(item_id, 0))


func can_add_stock() -> bool:
	return get_total_stock() < get_shelf_capacity()


func add_stock(item_id: String, amount: int = 1) -> bool:
	if not can_add_stock():
		return false
	stock[item_id] = get_item_stock(item_id) + amount
	stock_changed.emit(item_id, stock[item_id])
	return true


func take_stock(item_id: String) -> bool:
	var current: int = get_item_stock(item_id)
	if current <= 0:
		return false
	stock[item_id] = current - 1
	stock_changed.emit(item_id, stock[item_id])
	return true


func complete_sale(item_id: String, is_critic: bool, world_pos: Vector2) -> float:
	var price: float = get_item_price(item_id)
	if is_critic:
		price *= 2.0

	var is_crit: bool = randf() < get_crit_chance()
	if is_crit:
		price *= 2.0

	price = roundf(price * 100.0) / 100.0
	cups_sold += 1
	add_money(price)
	sale_completed.emit(item_id, price, is_crit, world_pos)
	return price


# --- Upgrades ---

func get_upgrade_level(upgrade_id: String) -> int:
	return int(upgrade_levels.get(upgrade_id, 0))


func get_upgrade_cost(upgrade_id: String) -> float:
	var upg: UpgradeData = upgrades.get(upgrade_id)
	if upg == null:
		return INF
	var lvl: int = get_upgrade_level(upgrade_id)
	return roundf(upg.base_cost * pow(upg.cost_growth, float(lvl)))


func is_upgrade_maxed(upgrade_id: String) -> bool:
	var upg: UpgradeData = upgrades.get(upgrade_id)
	if upg == null:
		return true
	return get_upgrade_level(upgrade_id) >= upg.max_level


func is_upgrade_unlocked(upgrade_id: String) -> bool:
	var upg: UpgradeData = upgrades.get(upgrade_id)
	if upg == null:
		return false
	for req_id in upg.requires:
		if get_upgrade_level(req_id) <= 0:
			return false
	return true


func can_buy_upgrade(upgrade_id: String) -> bool:
	if not is_upgrade_unlocked(upgrade_id):
		return false
	if is_upgrade_maxed(upgrade_id):
		return false
	return money + 0.001 >= get_upgrade_cost(upgrade_id)


func has_any_affordable_upgrade() -> bool:
	for upg_id in upgrades.keys():
		if can_buy_upgrade(upg_id):
			return true
	return false


func buy_upgrade(upgrade_id: String) -> bool:
	if not can_buy_upgrade(upgrade_id):
		return false
	var cost: float = get_upgrade_cost(upgrade_id)
	if not spend_money(cost):
		return false
	var new_lvl: int = get_upgrade_level(upgrade_id) + 1
	upgrade_levels[upgrade_id] = new_lvl
	upgrade_purchased.emit(upgrade_id, new_lvl)
	save_game()
	return true


# --- Computed Stats ---

func is_item_unlocked(item_id: String) -> bool:
	var item: MenuItemData = menu_items.get(item_id)
	if item == null:
		return false
	if item.unlocked_by_default:
		return true
	for upg_id in upgrades.keys():
		var upg: UpgradeData = upgrades[upg_id]
		if upg.effect_type == "unlock_item" and upg.target_id == item_id:
			return get_upgrade_level(upg_id) > 0
	return false


func get_unlocked_item_ids() -> Array[String]:
	var result: Array[String] = []
	for item_id in menu_items.keys():
		if is_item_unlocked(item_id):
			result.append(item_id)
	return result


func get_brew_speed_mult() -> float:
	return 1.0 + float(get_upgrade_level("faster_pour")) * 0.35


func get_hover_power() -> float:
	# Base hover speed multiplier is 1.0 (full manual speed); upgrades boost it!
	return 1.0 + float(get_upgrade_level("hover_focus")) * 0.45


func get_auto_barista_rate() -> float:
	return float(get_upgrade_level("auto_barista")) * 0.40


func get_register_speed_mult() -> float:
	return 1.0 + float(get_upgrade_level("quick_register")) * 0.40


func get_auto_cashier_rate() -> float:
	return float(get_upgrade_level("auto_cashier")) * 0.45


func get_item_price(item_id: String) -> float:
	var item: MenuItemData = menu_items.get(item_id)
	if item == null:
		return 1.0
	var price_mult: float = 1.0 + float(get_upgrade_level("better_beans")) * 0.30
	var weather_mult: float = float(WEATHER_INFO[weather]["price_mult"])
	return item.base_price * price_mult * weather_mult


func get_crit_chance() -> float:
	return float(get_upgrade_level("latte_art")) * 0.12


func get_shelf_capacity() -> int:
	return 6 + get_upgrade_level("bigger_counter") * 3


func get_customer_spawn_interval() -> float:
	var flow_bonus: float = 1.0 + float(get_upgrade_level("cozy_decor")) * 0.20
	var weather_mult: float = float(WEATHER_INFO[weather]["spawn_mult"])
	return maxf(0.9, 3.6 / (flow_bonus * weather_mult))


func get_max_queue_size() -> int:
	return 4 + get_upgrade_level("cozy_decor")


func are_critics_unlocked() -> bool:
	return get_upgrade_level("vip_marketing") > 0


# --- Formatting & Persistence ---

func format_money(amount: float) -> String:
	if amount >= 1_000_000.0:
		return "$%.2fM" % (amount / 1_000_000.0)
	if amount >= 10_000.0:
		return "$%.1fK" % (amount / 1_000.0)
	if absf(amount - roundf(amount)) < 0.01:
		return "$%d" % int(roundf(amount))
	return "$%.2f" % amount


func save_game() -> void:
	var data: Dictionary = {
		"money": money,
		"total_earned": total_earned,
		"cups_sold": cups_sold,
		"weather": weather,
		"stock": stock,
		"upgrade_levels": upgrade_levels,
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(data, "\t"))


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var data: Dictionary = parsed
	money = float(data.get("money", 0.0))
	total_earned = float(data.get("total_earned", 0.0))
	cups_sold = int(data.get("cups_sold", 0))
	var saved_weather: String = str(data.get("weather", "sunny"))
	if WEATHER_INFO.has(saved_weather):
		weather = saved_weather

	var saved_stock: Variant = data.get("stock", {})
	if typeof(saved_stock) == TYPE_DICTIONARY:
		for item_id in stock.keys():
			stock[item_id] = int(saved_stock.get(item_id, 0))

	var saved_upgrades: Variant = data.get("upgrade_levels", {})
	if typeof(saved_upgrades) == TYPE_DICTIONARY:
		for upg_id in upgrade_levels.keys():
			var upg: UpgradeData = upgrades[upg_id]
			upgrade_levels[upg_id] = clampi(int(saved_upgrades.get(upg_id, 0)), 0, upg.max_level)


func reset_save() -> void:
	_init_empty_state()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	money_changed.emit(money)
	weather_changed.emit(weather)
	for item_id in stock.keys():
		stock_changed.emit(item_id, 0)
	state_reset.emit()
