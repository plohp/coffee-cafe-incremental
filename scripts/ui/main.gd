extends Control

const COL_BG := Color(0.14, 0.09, 0.06)
const COL_PANEL := Color(0.20, 0.13, 0.09)
const COL_ACCENT := Color(0.84, 0.56, 0.25)
const COL_GOLD := Color(0.96, 0.74, 0.29)
const COL_CREAM := Color(0.99, 0.95, 0.88)
const COL_MUTED := Color(0.76, 0.67, 0.57)

var _root_margin: MarginContainer
var _rank_label: Label
var _mute_btn: Button
var _money_label: Label
var _rates_label: Label
var _rush_bar: ProgressBar
var _rush_label: Label
var _order_label: Label
var _order_bar: ProgressBar

var _tab_index: int = 0
var _buy_mode: int = 1 # 1, 5, or 0 (Max)
var _buy_mode_bar: HBoxContainer
var _buy_mode_buttons: Dictionary = {}

var _gen_scroll: ScrollContainer
var _gen_list: VBoxContainer
var _gen_cards: Dictionary = {}

var _upg_scroll: ScrollContainer
var _upg_list: VBoxContainer
var _upg_cards: Dictionary = {}

var _roast_scroll: ScrollContainer
var _prestige_desc: Label
var _prestige_btn: Button
var _stats_label: Label
var _reset_confirm: bool = false
var _reset_btn: Button

var _nav_buttons: Array[Button] = []

var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_timer: float = 0.0

var _modal_backdrop: ColorRect
var _modal_title: Label
var _modal_body: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_apply_safe_area()
	get_viewport().size_changed.connect(_apply_safe_area)

	GameState.state_changed.connect(_refresh_ui)
	GameState.order_completed.connect(_on_order_completed)
	GameState.rush_activated.connect(_on_rush_activated)
	GameState.prestige_completed.connect(_on_prestige_completed)
	GameState.offline_earnings_ready.connect(_on_offline_earnings)

	var pending: Dictionary = GameState.consume_pending_offline_earnings()
	if float(pending["earnings"]) > 0.0:
		_on_offline_earnings(float(pending["earnings"]), int(pending["seconds"]))

	_switch_tab(0)
	_refresh_ui()


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer = maxf(0.0, _toast_timer - delta)
		if _toast_timer <= 0.0:
			_toast_panel.visible = false


func _apply_safe_area() -> void:
	if _root_margin == null:
		return
	var top_pad: int = 10
	var bottom_pad: int = 10
	if OS.has_feature("android") or OS.has_feature("ios"):
		var win_size: Vector2i = DisplayServer.window_get_size()
		var safe: Rect2i = DisplayServer.get_display_safe_area()
		var vp_size: Vector2 = get_viewport_rect().size
		if win_size.y > 0 and vp_size.y > 0.0:
			var scale_y: float = vp_size.y / float(win_size.y)
			top_pad = maxi(10, int(ceil(float(safe.position.y) * scale_y)))
			var bottom_px: int = maxi(0, win_size.y - (safe.position.y + safe.size.y))
			bottom_pad = maxi(10, int(ceil(float(bottom_px) * scale_y)))
	_root_margin.add_theme_constant_override("margin_top", top_pad)
	_root_margin.add_theme_constant_override("margin_bottom", bottom_pad)
	_root_margin.add_theme_constant_override("margin_left", 10)
	_root_margin.add_theme_constant_override("margin_right", 10)


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = COL_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_root_margin = MarginContainer.new()
	_root_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root_margin)

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 8)
	_root_margin.add_child(main_vbox)

	# 1. Top HUD Panel
	main_vbox.add_child(_build_hud_panel())

	# 2. Active Customer Order Strip
	main_vbox.add_child(_build_order_strip())

	# 3. Interactive Multi-Touch Cafe Stage
	var stage_frame := PanelContainer.new()
	stage_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_frame.size_flags_stretch_ratio = 0.44
	var stage_style := StyleBoxFlat.new()
	stage_style.bg_color = Color(0.16, 0.10, 0.06)
	stage_style.border_color = Color(0.42, 0.27, 0.17)
	stage_style.set_border_width_all(2)
	stage_style.set_corner_radius_all(14)
	stage_frame.add_theme_stylebox_override("panel", stage_style)
	main_vbox.add_child(stage_frame)

	var cafe_stage := CafeStage.new()
	cafe_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cafe_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_frame.add_child(cafe_stage)

	# 4. Bottom Tab Content Panel
	var bottom_panel := PanelContainer.new()
	bottom_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bottom_panel.size_flags_stretch_ratio = 0.56
	var bot_style := StyleBoxFlat.new()
	bot_style.bg_color = COL_PANEL
	bot_style.border_color = Color(0.36, 0.23, 0.15)
	bot_style.set_border_width_all(1)
	bot_style.set_corner_radius_all(14)
	bot_style.content_margin_left = 8
	bot_style.content_margin_right = 8
	bot_style.content_margin_top = 8
	bot_style.content_margin_bottom = 8
	bottom_panel.add_theme_stylebox_override("panel", bot_style)
	main_vbox.add_child(bottom_panel)

	var bottom_vbox := VBoxContainer.new()
	bottom_vbox.add_theme_constant_override("separation", 6)
	bottom_panel.add_child(bottom_vbox)

	# Buy quantity selector (for Generators tab)
	_buy_mode_bar = _build_buy_mode_bar()
	bottom_vbox.add_child(_buy_mode_bar)

	# Tab 0: Generators list
	_gen_scroll = _make_touch_scroll()
	bottom_vbox.add_child(_gen_scroll)
	_gen_list = VBoxContainer.new()
	_gen_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gen_list.add_theme_constant_override("separation", 8)
	_gen_scroll.add_child(_gen_list)
	for def in GameState.GENERATOR_DEFS:
		var card := UpgradeCard.new()
		card.setup(def["id"], def["icon"], def["accent"], def["name"])
		card.buy_pressed.connect(_on_buy_generator)
		_gen_list.add_child(card)
		_gen_cards[def["id"]] = card

	# Tab 1: Upgrades list
	_upg_scroll = _make_touch_scroll()
	bottom_vbox.add_child(_upg_scroll)
	_upg_list = VBoxContainer.new()
	_upg_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_upg_list.add_theme_constant_override("separation", 8)
	_upg_scroll.add_child(_upg_list)
	for upg in GameState.UPGRADE_DEFS:
		var card := UpgradeCard.new()
		card.setup(upg["id"], upg["icon"], Color(0.66, 0.42, 0.21), upg["name"])
		card.buy_pressed.connect(_on_buy_upgrade)
		_upg_list.add_child(card)
		_upg_cards[upg["id"]] = card

	# Tab 2: Roastery / Prestige / Stats
	_roast_scroll = _make_touch_scroll()
	bottom_vbox.add_child(_roast_scroll)
	_roast_scroll.add_child(_build_roastery_tab())

	# 5. Bottom Navigation Bar
	main_vbox.add_child(_build_nav_bar())

	# 6. Floating Toast & Modal Overlay
	_build_toast()
	_build_modal()


func _build_hud_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = COL_PANEL
	style.border_color = Color(0.45, 0.29, 0.18)
	style.set_border_width_all(1)
	style.set_corner_radius_all(14)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	var top_row := HBoxContainer.new()
	vbox.add_child(top_row)

	_rank_label = Label.new()
	_rank_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rank_label.add_theme_font_size_override("font_size", 14)
	_rank_label.add_theme_color_override("font_color", COL_GOLD)
	top_row.add_child(_rank_label)

	_mute_btn = Button.new()
	_mute_btn.custom_minimum_size = Vector2(76, 30)
	_mute_btn.focus_mode = Control.FOCUS_NONE
	_mute_btn.add_theme_font_size_override("font_size", 12)
	_mute_btn.pressed.connect(_on_toggle_mute)
	_style_small_button(_mute_btn, Color(0.32, 0.21, 0.14))
	top_row.add_child(_mute_btn)

	_money_label = Label.new()
	_money_label.add_theme_font_size_override("font_size", 32)
	_money_label.add_theme_color_override("font_color", COL_CREAM)
	vbox.add_child(_money_label)

	_rates_label = Label.new()
	_rates_label.add_theme_font_size_override("font_size", 13)
	_rates_label.add_theme_color_override("font_color", COL_MUTED)
	vbox.add_child(_rates_label)

	# Espresso Rush bar
	var rush_row := HBoxContainer.new()
	rush_row.add_theme_constant_override("separation", 8)
	vbox.add_child(rush_row)

	_rush_label = Label.new()
	_rush_label.custom_minimum_size = Vector2(126, 0)
	_rush_label.add_theme_font_size_override("font_size", 12)
	_rush_label.add_theme_color_override("font_color", COL_GOLD)
	rush_row.add_child(_rush_label)

	_rush_bar = ProgressBar.new()
	_rush_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rush_bar.custom_minimum_size = Vector2(0, 14)
	_rush_bar.show_percentage = false
	_rush_bar.max_value = 100.0
	_style_progress_bar(_rush_bar, Color(0.32, 0.21, 0.14), COL_GOLD)
	rush_row.add_child(_rush_bar)

	return panel


func _build_order_strip() -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.24, 0.16, 0.11)
	style.border_color = Color(0.45, 0.30, 0.19)
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	_order_label = Label.new()
	_order_label.add_theme_font_size_override("font_size", 13)
	_order_label.add_theme_color_override("font_color", COL_CREAM)
	vbox.add_child(_order_label)

	_order_bar = ProgressBar.new()
	_order_bar.custom_minimum_size = Vector2(0, 8)
	_order_bar.show_percentage = false
	_order_bar.max_value = 100.0
	_style_progress_bar(_order_bar, Color(0.16, 0.10, 0.07), Color(0.47, 0.72, 0.42))
	vbox.add_child(_order_bar)

	return panel


func _build_buy_mode_bar() -> HBoxContainer:
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)

	var lbl := Label.new()
	lbl.text = "Equipment & Staff"
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", COL_CREAM)
	hbox.add_child(lbl)

	for mode_info in [{"mode": 1, "label": "1x"}, {"mode": 5, "label": "5x"}, {"mode": 0, "label": "Max"}]:
		var btn := Button.new()
		btn.text = mode_info["label"]
		btn.custom_minimum_size = Vector2(54, 34)
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 13)
		var m: int = mode_info["mode"]
		btn.pressed.connect(func() -> void:
			_buy_mode = m
			_refresh_buy_mode_buttons()
			_refresh_ui()
		)
		hbox.add_child(btn)
		_buy_mode_buttons[m] = btn

	_refresh_buy_mode_buttons()
	return hbox


func _refresh_buy_mode_buttons() -> void:
	for m in _buy_mode_buttons.keys():
		var btn: Button = _buy_mode_buttons[m]
		var active: bool = (m == _buy_mode)
		_style_small_button(btn, COL_ACCENT if active else Color(0.30, 0.20, 0.14))


func _make_touch_scroll() -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = false
	return scroll


func _build_roastery_tab() -> VBoxContainer:
	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 10)

	# Prestige card
	var p_card := PanelContainer.new()
	var p_style := StyleBoxFlat.new()
	p_style.bg_color = Color(0.27, 0.18, 0.11)
	p_style.border_color = COL_GOLD
	p_style.set_border_width_all(1)
	p_style.set_corner_radius_all(12)
	p_style.content_margin_left = 12
	p_style.content_margin_right = 12
	p_style.content_margin_top = 10
	p_style.content_margin_bottom = 10
	p_card.add_theme_stylebox_override("panel", p_style)
	vbox.add_child(p_card)

	var p_vbox := VBoxContainer.new()
	p_vbox.add_theme_constant_override("separation", 8)
	p_card.add_child(p_vbox)

	var p_title := Label.new()
	p_title.text = "Open New Franchise (Prestige)"
	p_title.add_theme_font_size_override("font_size", 16)
	p_title.add_theme_color_override("font_color", COL_GOLD)
	p_vbox.add_child(p_title)

	_prestige_desc = Label.new()
	_prestige_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prestige_desc.add_theme_font_size_override("font_size", 13)
	_prestige_desc.add_theme_color_override("font_color", COL_CREAM)
	p_vbox.add_child(_prestige_desc)

	_prestige_btn = Button.new()
	_prestige_btn.custom_minimum_size = Vector2(0, 48)
	_prestige_btn.focus_mode = Control.FOCUS_NONE
	_prestige_btn.add_theme_font_size_override("font_size", 15)
	_prestige_btn.pressed.connect(_on_prestige_pressed)
	_style_small_button(_prestige_btn, Color(0.76, 0.50, 0.18))
	p_vbox.add_child(_prestige_btn)

	# Stats card
	var s_card := PanelContainer.new()
	var s_style := StyleBoxFlat.new()
	s_style.bg_color = Color(0.24, 0.16, 0.11)
	s_style.set_corner_radius_all(12)
	s_style.content_margin_left = 12
	s_style.content_margin_right = 12
	s_style.content_margin_top = 10
	s_style.content_margin_bottom = 10
	s_card.add_theme_stylebox_override("panel", s_style)
	vbox.add_child(s_card)

	_stats_label = Label.new()
	_stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stats_label.add_theme_font_size_override("font_size", 13)
	_stats_label.add_theme_color_override("font_color", COL_CREAM)
	s_card.add_child(_stats_label)

	# Save / Reset row
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	vbox.add_child(actions)

	var save_btn := Button.new()
	save_btn.text = "Save Now"
	save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_btn.custom_minimum_size = Vector2(0, 46)
	save_btn.focus_mode = Control.FOCUS_NONE
	save_btn.pressed.connect(func() -> void:
		GameState.save_game()
		_show_toast("Cafe progress saved!")
	)
	_style_small_button(save_btn, Color(0.32, 0.48, 0.30))
	actions.add_child(save_btn)

	_reset_btn = Button.new()
	_reset_btn.text = "Reset Save"
	_reset_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reset_btn.custom_minimum_size = Vector2(0, 46)
	_reset_btn.focus_mode = Control.FOCUS_NONE
	_reset_btn.pressed.connect(_on_reset_pressed)
	_style_small_button(_reset_btn, Color(0.54, 0.22, 0.19))
	actions.add_child(_reset_btn)

	return vbox


func _build_nav_bar() -> HBoxContainer:
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	var titles: Array[String] = ["Brew & Staff", "Upgrades", "Roastery"]
	for i in range(titles.size()):
		var btn := Button.new()
		btn.text = titles[i]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 52)
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 14)
		var idx: int = i
		btn.pressed.connect(func() -> void: _switch_tab(idx))
		hbox.add_child(btn)
		_nav_buttons.append(btn)
	return hbox


func _build_toast() -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.offset_top = 18
	_toast_panel.offset_left = -180
	_toast_panel.offset_right = 180
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.16, 0.10, 0.06, 0.95)
	style.border_color = COL_GOLD
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	_toast_panel.add_theme_stylebox_override("panel", style)
	add_child(_toast_panel)

	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 14)
	_toast_label.add_theme_color_override("font_color", COL_GOLD)
	_toast_panel.add_child(_toast_label)


func _build_modal() -> void:
	_modal_backdrop = ColorRect.new()
	_modal_backdrop.visible = false
	_modal_backdrop.color = Color(0.0, 0.0, 0.0, 0.65)
	_modal_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_modal_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.add_child(center)

	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(360, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.22, 0.14, 0.09)
	style.border_color = COL_GOLD
	style.set_border_width_all(2)
	style.set_corner_radius_all(16)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 16
	style.content_margin_bottom = 16
	box.add_theme_stylebox_override("panel", style)
	center.add_child(box)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	box.add_child(vbox)

	_modal_title = Label.new()
	_modal_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_modal_title.add_theme_font_size_override("font_size", 18)
	_modal_title.add_theme_color_override("font_color", COL_GOLD)
	vbox.add_child(_modal_title)

	_modal_body = Label.new()
	_modal_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_modal_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_modal_body.add_theme_font_size_override("font_size", 14)
	_modal_body.add_theme_color_override("font_color", COL_CREAM)
	vbox.add_child(_modal_body)

	var ok_btn := Button.new()
	ok_btn.text = "Collect & Brew!"
	ok_btn.custom_minimum_size = Vector2(0, 48)
	ok_btn.focus_mode = Control.FOCUS_NONE
	ok_btn.pressed.connect(func() -> void: _modal_backdrop.visible = false)
	_style_small_button(ok_btn, COL_ACCENT)
	vbox.add_child(ok_btn)


func _switch_tab(idx: int) -> void:
	_tab_index = idx
	_reset_confirm = false
	_reset_btn.text = "Reset Save"
	_buy_mode_bar.visible = (idx == 0)
	_gen_scroll.visible = (idx == 0)
	_upg_scroll.visible = (idx == 1)
	_roast_scroll.visible = (idx == 2)
	for i in range(_nav_buttons.size()):
		var active: bool = (i == idx)
		_style_small_button(_nav_buttons[i], COL_ACCENT if active else Color(0.26, 0.17, 0.11))
	_refresh_ui()


func _refresh_ui() -> void:
	_rank_label.text = GameState.get_cafe_rank_name()
	_mute_btn.text = "MUTED" if SfxManager.muted else "SFX ON"
	_money_label.text = NumberFormat.format_money(GameState.money)

	var rate_str: String = "%s/s  |  %s/tap" % [
		NumberFormat.format_money(GameState.get_income_per_second()),
		NumberFormat.format_money(GameState.get_tap_value()),
	]
	if GameState.golden_beans > 0:
		rate_str += "  |  %d Golden Beans (+%d%%)" % [GameState.golden_beans, GameState.golden_beans * 20]
	_rates_label.text = rate_str

	# Rush bar
	if GameState.is_rush_active():
		_rush_label.text = "RUSH %.0fx (%.1fs)" % [GameState.get_rush_multiplier(), GameState.rush_time_left]
		_rush_bar.value = (GameState.rush_time_left / GameState.RUSH_DURATION) * 100.0
	else:
		_rush_label.text = "Espresso Rush"
		_rush_bar.value = GameState.rush_charge * 100.0

	# Customer order
	var order: Dictionary = GameState.get_current_order()
	_order_label.text = "Order: %s (%d/%d)  ->  +%s" % [
		order["title"],
		int(order["progress"]),
		int(order["target"]),
		NumberFormat.format_money(float(order["reward"])),
	]
	_order_bar.value = (float(order["progress"]) / maxf(1.0, float(order["target"]))) * 100.0

	# Generators tab
	if _tab_index == 0:
		for def in GameState.GENERATOR_DEFS:
			var gid: String = def["id"]
			var card: UpgradeCard = _gen_cards[gid]
			var owned: int = int(GameState.generators.get(gid, 0))
			var unit_power: float = GameState.get_generator_unit_cps(gid)
			var desc: String
			if def["kind"] == "tap":
				desc = "+%s/tap each" % NumberFormat.format_money(unit_power)
			else:
				desc = "+%s/s each" % NumberFormat.format_money(unit_power)

			var buy_qty: int = _buy_mode
			var cost: float
			var btn_text: String
			var affordable: bool
			if buy_qty == 0:
				var max_qty: int = GameState.get_max_affordable_count(gid)
				if max_qty > 0:
					cost = GameState.get_generator_cost(gid, max_qty)
					btn_text = "x%d\n%s" % [max_qty, NumberFormat.format_money(cost)]
					affordable = true
				else:
					cost = GameState.get_generator_cost(gid, 1)
					btn_text = "x1\n%s" % NumberFormat.format_money(cost)
					affordable = false
			else:
				cost = GameState.get_generator_cost(gid, buy_qty)
				btn_text = ("x%d\n%s" % [buy_qty, NumberFormat.format_money(cost)]) if buy_qty > 1 else NumberFormat.format_money(cost)
				affordable = GameState.money >= cost

			card.update_display("Lv.%d" % owned, desc, btn_text, affordable, false)

	# Upgrades affordability indicator on nav button
	var affordable_upgs: int = 0
	for upg in GameState.UPGRADE_DEFS:
		var uid: String = upg["id"]
		var purchased: bool = bool(GameState.purchased_upgrades.get(uid, false))
		var unlocked: bool = GameState.is_upgrade_unlocked(upg)
		if not purchased and unlocked and GameState.money >= float(upg["cost"]):
			affordable_upgs += 1
		if _tab_index == 1:
			var card: UpgradeCard = _upg_cards[uid]
			card.visible = unlocked
			card.update_display(
				"DONE" if purchased else "",
				upg["desc"],
				NumberFormat.format_money(float(upg["cost"])),
				GameState.money >= float(upg["cost"]),
				purchased
			)

	_nav_buttons[1].text = ("Upgrades (%d)" % affordable_upgs) if affordable_upgs > 0 else "Upgrades"

	# Roastery tab
	if _tab_index == 2:
		var pending_beans: int = GameState.get_pending_golden_beans()
		if pending_beans > 0:
			_prestige_desc.text = "Reset this cafe to claim +%d Golden Beans (+%d%% permanent global income). You currently have %d Golden Beans." % [
				pending_beans, pending_beans * 20, GameState.golden_beans
			]
			_prestige_btn.text = "Open Franchise (+%d Golden Beans)" % pending_beans
			_prestige_btn.disabled = false
		else:
			var needed: float = maxf(0.0, GameState.PRESTIGE_THRESHOLD - GameState.run_earned)
			_prestige_desc.text = "Earn %s in a single cafe run to open a new franchise for permanent Golden Bean multipliers (+20%% each). Remaining: %s." % [
				NumberFormat.format_money(GameState.PRESTIGE_THRESHOLD),
				NumberFormat.format_money(needed),
			]
			_prestige_btn.text = "Earn %s to Unlock" % NumberFormat.format_money(GameState.PRESTIGE_THRESHOLD)
			_prestige_btn.disabled = true

		_stats_label.text = "Cafe Statistics\n" \
			+ "- Lifetime Earned: %s\n" % NumberFormat.format_money(GameState.lifetime_earned) \
			+ "- Current Run Earned: %s\n" % NumberFormat.format_money(GameState.run_earned) \
			+ "- Cups Brewed (Taps): %s\n" % NumberFormat.format_number(float(GameState.cups_brewed)) \
			+ "- Best Income Rate: %s/s\n" % NumberFormat.format_money(GameState.best_cps) \
			+ "- Franchises Opened: %d  |  Golden Beans: %d\n" % [GameState.franchises_opened, GameState.golden_beans] \
			+ "- Play Time: %s" % NumberFormat.format_duration(int(GameState.play_time_seconds))


func _on_buy_generator(gen_id: String) -> void:
	GameState.buy_generator(gen_id, _buy_mode)


func _on_buy_upgrade(upg_id: String) -> void:
	GameState.buy_upgrade(upg_id)


func _on_toggle_mute() -> void:
	SfxManager.set_muted(not SfxManager.muted)
	GameState.save_game()
	_refresh_ui()


func _on_prestige_pressed() -> void:
	var gained: int = GameState.perform_prestige()
	if gained > 0:
		_switch_tab(0)


func _on_reset_pressed() -> void:
	if not _reset_confirm:
		_reset_confirm = true
		_reset_btn.text = "Tap Again to Confirm"
		return
	_reset_confirm = false
	_reset_btn.text = "Reset Save"
	GameState.hard_reset()
	_show_toast("Save data reset.")


func _on_order_completed(order_title: String, reward: float) -> void:
	_show_toast("%s Complete! +%s" % [order_title, NumberFormat.format_money(reward)])


func _on_rush_activated(_duration: float, multiplier: float) -> void:
	_show_toast("ESPRESSO RUSH! %.0fx Earnings!" % multiplier)


func _on_prestige_completed(beans_gained: int, total_beans: int) -> void:
	_show_toast("Franchise Opened! +%d Golden Beans (Total: %d)" % [beans_gained, total_beans])


func _on_offline_earnings(earnings: float, elapsed_seconds: int) -> void:
	_modal_title.text = "Welcome Back, Barista!"
	_modal_body.text = "While you were away for %s, your cafe kept brewing and earned:\n\n+%s" % [
		NumberFormat.format_duration(elapsed_seconds),
		NumberFormat.format_money(earnings),
	]
	_modal_backdrop.visible = true


func _show_toast(message: String) -> void:
	_toast_label.text = message
	_toast_panel.visible = true
	_toast_timer = 2.6


func _style_small_button(btn: Button, bg_color: Color) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = bg_color
	normal.border_color = bg_color.lightened(0.25)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(10)

	var pressed := StyleBoxFlat.new()
	pressed.bg_color = bg_color.darkened(0.2)
	pressed.set_corner_radius_all(10)

	var disabled := StyleBoxFlat.new()
	disabled.bg_color = Color(0.24, 0.18, 0.14)
	disabled.set_corner_radius_all(10)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", normal)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_color_override("font_color", COL_CREAM)
	btn.add_theme_color_override("font_disabled_color", Color(0.58, 0.50, 0.44))


func _style_progress_bar(bar: ProgressBar, bg_col: Color, fill_col: Color) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = bg_col
	bg.set_corner_radius_all(6)

	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_col
	fill.set_corner_radius_all(6)

	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
