extends Node2D

const DOOR_POS: Vector2 = Vector2(145, 625)
const PICKUP_WAIT_BASE: Vector2 = Vector2(560, 440)
const REGISTER_QUEUE_START: Vector2 = Vector2(960, 420)
const QUEUE_SPACING_Y: float = 58.0

var _floor: CafeFloor
var _world_layer: Node2D
var _customers_layer: Node2D
var _fx_layer: Node2D

var _brewers: Dictionary = {} # item_id -> CafeStation
var _pickup_counter: PickupCounter
var _register_station: CafeStation

var _customers: Array[CafeCustomer] = []
var _register_queue: Array[CafeCustomer] = []
var _spawn_timer: float = 1.2

# HUD references
var _hud_layer: CanvasLayer
var _money_label: Label
var _cups_label: Label
var _weather_label: Label
var _skill_tree_btn: Button
var _hint_label: Label
var _skill_tree: SkillTreePanel


func _ready() -> void:
	randomize()
	_build_world()
	_build_hud()
	_connect_signals()
	_refresh_station_unlocks()
	_refresh_hud()


func _process(delta: float) -> void:
	# Spawn customers up to max capacity
	var max_total_customers: int = GameState.get_max_queue_size() + 2
	if _customers.size() < max_total_customers:
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			_spawn_customer()
			_spawn_timer = GameState.get_customer_spawn_interval()

	# Tell register whether the front customer is physically at the counter
	var front_ready: bool = false
	if not _register_queue.is_empty():
		var front: CafeCustomer = _register_queue[0]
		if is_instance_valid(front) and front.state == CafeCustomer.State.IN_QUEUE:
			front_ready = true
	_register_station.has_customer_waiting = front_ready


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_ev: InputEventKey = event
		if key_ev.pressed and not key_ev.echo:
			if key_ev.keycode == KEY_TAB:
				_toggle_skill_tree()
				get_viewport().set_input_as_handled()
			elif key_ev.keycode == KEY_ESCAPE and _skill_tree.visible:
				_skill_tree.close_tree()
				get_viewport().set_input_as_handled()


func _build_world() -> void:
	_floor = CafeFloor.new()
	add_child(_floor)

	_world_layer = Node2D.new()
	add_child(_world_layer)

	# Brewer stations (left-to-center bar)
	_brewers["drip"] = _create_station(
		CafeStation.StationKind.BREWER,
		"drip",
		"Drip Brewer",
		Vector2(210, 265),
		Color(0.36, 0.24, 0.18),
		Color(0.86, 0.62, 0.36)
	)
	_brewers["latte"] = _create_station(
		CafeStation.StationKind.BREWER,
		"latte",
		"Espresso Bar",
		Vector2(360, 265),
		Color(0.42, 0.28, 0.21),
		Color(0.88, 0.72, 0.48)
	)
	_brewers["matcha"] = _create_station(
		CafeStation.StationKind.BREWER,
		"matcha",
		"Matcha Whisk",
		Vector2(510, 265),
		Color(0.28, 0.36, 0.25),
		Color(0.56, 0.78, 0.50)
	)

	# Pickup Counter (center-right)
	_pickup_counter = PickupCounter.new()
	_pickup_counter.position = Vector2(720, 265)
	_world_layer.add_child(_pickup_counter)

	# Cashier Register (right side)
	_register_station = _create_station(
		CafeStation.StationKind.REGISTER,
		"",
		"Cash Register",
		Vector2(960, 265),
		Color(0.28, 0.33, 0.35),
		Color(0.54, 0.78, 0.84)
	)
	_register_station.action_completed.connect(_on_register_served)

	_customers_layer = Node2D.new()
	add_child(_customers_layer)

	_fx_layer = Node2D.new()
	add_child(_fx_layer)


func _create_station(
	kind: CafeStation.StationKind,
	item_id: String,
	title: String,
	pos: Vector2,
	body_col: Color,
	accent_col: Color
) -> CafeStation:
	var station := CafeStation.new()
	station.kind = kind
	station.item_id = item_id
	station.station_title = title
	station.position = pos
	station.body_color = body_col
	station.accent_color = accent_col
	_world_layer.add_child(station)
	return station


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	add_child(_hud_layer)

	# Top bar
	var top_panel := PanelContainer.new()
	top_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_panel.custom_minimum_size = Vector2(0, 56)
	var top_style := StyleBoxFlat.new()
	top_style.bg_color = Color(0.16, 0.11, 0.09, 0.95)
	top_style.border_width_bottom = 2
	top_style.border_color = Color(0.45, 0.32, 0.24)
	top_panel.add_theme_stylebox_override("panel", top_style)
	_hud_layer.add_child(top_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	top_panel.add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 22)
	margin.add_child(hbox)

	_money_label = Label.new()
	_money_label.add_theme_font_size_override("font_size", 22)
	_money_label.add_theme_color_override("font_color", Color(0.98, 0.84, 0.42))
	hbox.add_child(_money_label)

	_cups_label = Label.new()
	_cups_label.add_theme_font_size_override("font_size", 16)
	_cups_label.add_theme_color_override("font_color", Color(0.90, 0.84, 0.76))
	hbox.add_child(_cups_label)

	_weather_label = Label.new()
	_weather_label.add_theme_font_size_override("font_size", 15)
	hbox.add_child(_weather_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(spacer)

	_skill_tree_btn = Button.new()
	_skill_tree_btn.text = "Skill Tree [Tab]"
	_skill_tree_btn.focus_mode = Control.FOCUS_NONE
	_skill_tree_btn.pressed.connect(_toggle_skill_tree)
	hbox.add_child(_skill_tree_btn)

	var reset_btn := Button.new()
	reset_btn.text = "Reset Save"
	reset_btn.focus_mode = Control.FOCUS_NONE
	reset_btn.pressed.connect(_on_reset_pressed)
	hbox.add_child(reset_btn)

	# Bottom hint bar
	_hint_label = Label.new()
	_hint_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_hint_label.offset_top = -34
	_hint_label.offset_bottom = -8
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if DisplayServer.is_touchscreen_available():
		_hint_label.text = "Hold or slide your fingers over Brewers & Cash Register to speed them up! Tap Skill Tree to upgrade."
	else:
		_hint_label.text = "Hover over Brewers to make drinks and over the Cash Register to serve guests. Press [Tab] for the Skill Tree!"
	_hint_label.add_theme_font_size_override("font_size", 14)
	_hint_label.add_theme_color_override("font_color", Color(0.92, 0.86, 0.76, 0.90))
	_hud_layer.add_child(_hint_label)

	# Skill Tree Overlay
	_skill_tree = SkillTreePanel.new()
	_skill_tree.visible = false
	_skill_tree.closed.connect(_on_skill_tree_closed)
	_hud_layer.add_child(_skill_tree)


func _connect_signals() -> void:
	GameState.money_changed.connect(func(_m: float) -> void: _refresh_hud())
	GameState.weather_changed.connect(func(_w: String) -> void: _refresh_hud())
	GameState.upgrade_purchased.connect(_on_upgrade_purchased)
	GameState.sale_completed.connect(_on_sale_completed)
	GameState.state_reset.connect(_on_state_reset)


func _refresh_station_unlocks() -> void:
	for item_id in _brewers.keys():
		var st: CafeStation = _brewers[item_id]
		st.visible = GameState.is_item_unlocked(item_id)


func _refresh_hud() -> void:
	_money_label.text = GameState.format_money(GameState.money)
	_cups_label.text = "Cups Sold: %d" % GameState.cups_sold

	var w_info: Dictionary = GameState.WEATHER_INFO[GameState.weather]
	_weather_label.text = "Weather: %s — %s" % [w_info["label"], w_info["desc"]]
	_weather_label.add_theme_color_override("font_color", w_info["color"])

	if GameState.has_any_affordable_upgrade():
		_skill_tree_btn.text = "★ Skill Tree [Tab] (Upgrade Ready!)"
	else:
		_skill_tree_btn.text = "Skill Tree [Tab]"


func _toggle_skill_tree() -> void:
	if _skill_tree.visible:
		_skill_tree.close_tree()
	else:
		_set_stations_input_blocked(true)
		_skill_tree.open_tree()


func _on_skill_tree_closed() -> void:
	_set_stations_input_blocked(false)
	_refresh_hud()


func _set_stations_input_blocked(blocked: bool) -> void:
	for st in _brewers.values():
		(st as CafeStation).input_blocked = blocked
	_register_station.input_blocked = blocked


func _spawn_customer() -> void:
	var unlocked: Array[String] = GameState.get_unlocked_item_ids()
	if unlocked.is_empty():
		return

	var chosen_item: String = unlocked[randi() % unlocked.size()]
	var is_critic: bool = GameState.are_critics_unlocked() and randf() < 0.22

	var customer := CafeCustomer.new()
	customer.position = DOOR_POS + Vector2(randf_range(-18.0, 18.0), randf_range(-8.0, 8.0))
	var pickup_spot: Vector2 = PICKUP_WAIT_BASE + Vector2(randf_range(-90.0, 140.0), randf_range(-40.0, 65.0))
	customer.setup(chosen_item, is_critic, pickup_spot, DOOR_POS)
	customer.entered_queue.connect(_on_customer_entered_queue)
	customer.exited_cafe.connect(_on_customer_exited)

	_customers_layer.add_child(customer)
	_customers.append(customer)


func _on_customer_entered_queue(customer: CafeCustomer) -> void:
	if not _register_queue.has(customer):
		_register_queue.append(customer)
		_update_queue_positions()


func _update_queue_positions() -> void:
	for i in range(_register_queue.size()):
		var c: CafeCustomer = _register_queue[i]
		if is_instance_valid(c):
			var slot: Vector2 = REGISTER_QUEUE_START + Vector2(0.0, float(i) * QUEUE_SPACING_Y)
			c.assign_queue_slot(slot)


func _on_register_served(_station: CafeStation) -> void:
	if _register_queue.is_empty():
		return
	var served: CafeCustomer = _register_queue.pop_front()
	if is_instance_valid(served):
		GameState.complete_sale(served.desired_item_id, served.is_critic, _register_station.position + Vector2(0, -54))
		served.finish_and_leave()
	_update_queue_positions()


func _on_customer_exited(customer: CafeCustomer) -> void:
	_customers.erase(customer)
	_register_queue.erase(customer)


func _on_sale_completed(_item_id: String, payout: float, is_crit: bool, world_pos: Vector2) -> void:
	var ft := FloatingText.new()
	ft.position = world_pos
	_fx_layer.add_child(ft)
	if is_crit:
		ft.setup("LATTE ART CRIT! +%s" % GameState.format_money(payout), Color(1.0, 0.86, 0.30), true)
	else:
		ft.setup("+%s" % GameState.format_money(payout), Color(0.62, 0.94, 0.56), false)
	_refresh_hud()


func _on_upgrade_purchased(_upgrade_id: String, _new_level: int) -> void:
	_refresh_station_unlocks()
	_refresh_hud()


func _on_reset_pressed() -> void:
	GameState.reset_save()


func _on_state_reset() -> void:
	for c in _customers:
		if is_instance_valid(c):
			c.queue_free()
	_customers.clear()
	_register_queue.clear()
	_refresh_station_unlocks()
	_refresh_hud()
