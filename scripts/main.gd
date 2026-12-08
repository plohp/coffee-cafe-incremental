extends Control

enum DrawerTab { UPGRADES, MENU, ROAST }

const COLOR_BG := Color(0.11, 0.07, 0.05, 1.0)
const COLOR_PANEL := Color(0.17, 0.11, 0.08, 1.0)
const COLOR_CARD := Color(0.23, 0.15, 0.10, 1.0)
const COLOR_CARD_BORDER := Color(0.42, 0.28, 0.19, 1.0)
const COLOR_ACCENT := Color(0.85, 0.56, 0.24, 1.0)
const COLOR_ACCENT_BRIGHT := Color(0.95, 0.70, 0.34, 1.0)
const COLOR_GREEN := Color(0.30, 0.64, 0.38, 1.0)
const COLOR_TEXT := Color(0.98, 0.94, 0.88, 1.0)
const COLOR_MUTED := Color(0.76, 0.67, 0.58, 1.0)

var _current_tab: DrawerTab = DrawerTab.UPGRADES
var _buy_mode: int = 1 # 1, 10, or -1 (MAX)

var _safe_margin: MarginContainer
var _coins_label: Label
var _cps_label: Label
var _beans_label: Label
var _flow_bar: ProgressBar
var _flow_label: Label

var _order_label: Label
var _order_bar: ProgressBar
var _order_claim_btn: Button

var _tab_buttons: Dictionary = {}
var _buy_mode_row: HBoxContainer
var _buy_mode_buttons: Dictionary = {}
var _list_container: VBoxContainer

var _upgrade_rows: Dictionary = {}
var _recipe_rows: Dictionary = {}
var _roast_panel: VBoxContainer
var _roast_info_label: Label
var _roast_stats_label: Label
var _roast_button: Button
var _reset_confirm_pending: bool = false
var _reset_button: Button

var _offline_overlay: ColorRect
var _offline_label: Label

var _ui_refresh_accum: float = 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_apply_safe_area_margins()

	GameState.state_changed.connect(_refresh_ui)
	GameState.order_updated.connect(_refresh_order_ui)
	GameState.offline_earnings_ready.connect(_show_offline_modal)

	_select_tab(DrawerTab.UPGRADES)
	_refresh_ui()
	_refresh_order_ui()


func _process(delta: float) -> void:
	_ui_refresh_accum += delta
	if _ui_refresh_accum >= 0.1:
		_ui_refresh_accum = 0.0
		_refresh_dynamic_hud()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _safe_margin != null:
		_apply_safe_area_margins()


func _apply_safe_area_margins() -> void:
	var top_pad := 18
	var bottom_pad := 18
	var safe_area := DisplayServer.get_display_safe_area()
	var screen_size := DisplayServer.screen_get_size()
	if screen_size.y > 0 and safe_area.size.y > 0:
		var scale_y := float(get_viewport_rect().size.y) / float(screen_size.y)
		top_pad = maxi(top_pad, int(ceil(float(safe_area.position.y) * scale_y)) + 8)
		var bottom_inset := screen_size.y - (safe_area.position.y + safe_area.size.y)
		bottom_pad = maxi(bottom_pad, int(ceil(float(bottom_inset) * scale_y)) + 8)

	_safe_margin.add_theme_constant_override("margin_top", top_pad)
	_safe_margin.add_theme_constant_override("margin_bottom", bottom_pad)
	_safe_margin.add_theme_constant_override("margin_left", 16)
	_safe_margin.add_theme_constant_override("margin_right", 16)


func _make_box(bg: Color, border: Color = Color.TRANSPARENT, radius: int = 14, pad: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	if border.a > 0.0:
		sb.border_color = border
		sb.border_width_left = 2
		sb.border_width_top = 2
		sb.border_width_right = 2
		sb.border_width_bottom = 2
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb


func _style_button(btn: Button, bg: Color, hover_bg: Color, disabled_bg: Color = Color(0.22, 0.18, 0.16, 0.7)) -> void:
	btn.add_theme_stylebox_override("normal", _make_box(bg, Color.TRANSPARENT, 12, 10))
	btn.add_theme_stylebox_override("hover", _make_box(hover_bg, Color.TRANSPARENT, 12, 10))
	btn.add_theme_stylebox_override("pressed", _make_box(bg.darkened(0.15), Color.TRANSPARENT, 12, 10))
	btn.add_theme_stylebox_override("disabled", _make_box(disabled_bg, Color.TRANSPARENT, 12, 10))
	btn.add_theme_color_override("font_color", COLOR_TEXT)
	btn.add_theme_color_override("font_hover_color", COLOR_TEXT)
	btn.add_theme_color_override("font_pressed_color", COLOR_TEXT)
	btn.add_theme_color_override("font_disabled_color", Color(0.58, 0.52, 0.48, 0.8))


func _build_ui() -> void:
	# Background fill
	var bg := ColorRect.new()
	bg.color = COLOR_BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_safe_margin = MarginContainer.new()
	_safe_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_safe_margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 10)
	_safe_margin.add_child(root_vbox)

	# --- 1. TOP HUD ---
	var hud_panel := PanelContainer.new()
	hud_panel.add_theme_stylebox_override("panel", _make_box(COLOR_PANEL, COLOR_CARD_BORDER, 16, 14))
	root_vbox.add_child(hud_panel)

	var hud_vbox := VBoxContainer.new()
	hud_vbox.add_theme_constant_override("separation", 6)
	hud_panel.add_child(hud_vbox)

	var header_row := HBoxContainer.new()
	hud_vbox.add_child(header_row)

	var title_lbl := Label.new()
	title_lbl.text = "COFFEE CAFE"
	title_lbl.add_theme_font_size_override("font_size", 20)
	title_lbl.add_theme_color_override("font_color", COLOR_ACCENT_BRIGHT)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(title_lbl)

	_beans_label = Label.new()
	_beans_label.text = "Golden Beans: 0"
	_beans_label.add_theme_font_size_override("font_size", 18)
	_beans_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	header_row.add_child(_beans_label)

	var currency_row := HBoxContainer.new()
	hud_vbox.add_child(currency_row)

	_coins_label = Label.new()
	_coins_label.text = "$0"
	_coins_label.add_theme_font_size_override("font_size", 40)
	_coins_label.add_theme_color_override("font_color", COLOR_TEXT)
	_coins_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	currency_row.add_child(_coins_label)

	_cps_label = Label.new()
	_cps_label.text = "$0/s"
	_cps_label.add_theme_font_size_override("font_size", 22)
	_cps_label.add_theme_color_override("font_color", COLOR_MUTED)
	_cps_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	currency_row.add_child(_cps_label)

	# Barista Flow bar
	var flow_row := HBoxContainer.new()
	flow_row.add_theme_constant_override("separation", 10)
	hud_vbox.add_child(flow_row)

	_flow_label = Label.new()
	_flow_label.text = "Flow 1.0x"
	_flow_label.custom_minimum_size = Vector2(110, 0)
	_flow_label.add_theme_font_size_override("font_size", 16)
	_flow_label.add_theme_color_override("font_color", COLOR_ACCENT_BRIGHT)
	flow_row.add_child(_flow_label)

	_flow_bar = ProgressBar.new()
	_flow_bar.min_value = 0.0
	_flow_bar.max_value = 1.0
	_flow_bar.show_percentage = false
	_flow_bar.custom_minimum_size = Vector2(0, 14)
	_flow_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_flow_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_flow_bar.add_theme_stylebox_override("background", _make_box(Color(0.12, 0.08, 0.06), Color.TRANSPARENT, 7, 0))
	_flow_bar.add_theme_stylebox_override("fill", _make_box(COLOR_ACCENT, Color.TRANSPARENT, 7, 0))
	flow_row.add_child(_flow_bar)

	# --- 2. CUSTOMER ORDER TICKET ---
	var order_panel := PanelContainer.new()
	order_panel.add_theme_stylebox_override("panel", _make_box(COLOR_CARD, COLOR_CARD_BORDER, 14, 10))
	root_vbox.add_child(order_panel)

	var order_hbox := HBoxContainer.new()
	order_hbox.add_theme_constant_override("separation", 10)
	order_panel.add_child(order_hbox)

	var order_left := VBoxContainer.new()
	order_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	order_left.add_theme_constant_override("separation", 4)
	order_hbox.add_child(order_left)

	_order_label = Label.new()
	_order_label.text = "Order: Serve 12 cups"
	_order_label.add_theme_font_size_override("font_size", 18)
	_order_label.add_theme_color_override("font_color", COLOR_TEXT)
	order_left.add_child(_order_label)

	_order_bar = ProgressBar.new()
	_order_bar.show_percentage = false
	_order_bar.custom_minimum_size = Vector2(0, 12)
	_order_bar.add_theme_stylebox_override("background", _make_box(Color(0.12, 0.08, 0.06), Color.TRANSPARENT, 6, 0))
	_order_bar.add_theme_stylebox_override("fill", _make_box(COLOR_GREEN, Color.TRANSPARENT, 6, 0))
	order_left.add_child(_order_bar)

	_order_claim_btn = Button.new()
	_order_claim_btn.text = "Claim"
	_order_claim_btn.custom_minimum_size = Vector2(132, 52)
	_order_claim_btn.add_theme_font_size_override("font_size", 18)
	_style_button(_order_claim_btn, COLOR_GREEN, COLOR_GREEN.lightened(0.12))
	_order_claim_btn.pressed.connect(_on_claim_order_pressed)
	order_hbox.add_child(_order_claim_btn)

	# --- 3. INTERACTIVE CAFE STAGE (TOUCH BREW AREA) ---
	var stage_panel := PanelContainer.new()
	stage_panel.clip_contents = true
	stage_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_panel.size_flags_stretch_ratio = 1.05
	stage_panel.add_theme_stylebox_override("panel", _make_box(COLOR_PANEL, COLOR_CARD_BORDER, 18, 0))
	root_vbox.add_child(stage_panel)

	var cafe_stage := CafeStage.new()
	cafe_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cafe_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cafe_stage.custom_minimum_size = Vector2(0, 260)
	stage_panel.add_child(cafe_stage)

	# --- 4. BOTTOM TABBED DRAWER ---
	var drawer_panel := PanelContainer.new()
	drawer_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drawer_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	drawer_panel.size_flags_stretch_ratio = 1.15
	drawer_panel.add_theme_stylebox_override("panel", _make_box(COLOR_PANEL, COLOR_CARD_BORDER, 18, 12))
	root_vbox.add_child(drawer_panel)

	var drawer_vbox := VBoxContainer.new()
	drawer_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drawer_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	drawer_vbox.add_theme_constant_override("separation", 10)
	drawer_panel.add_child(drawer_vbox)

	# Tab buttons (large mobile touch targets)
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	drawer_vbox.add_child(tab_row)

	var tab_defs := [
		[DrawerTab.UPGRADES, "Upgrades"],
		[DrawerTab.MENU, "Menu"],
		[DrawerTab.ROAST, "Roast"],
	]
	for td in tab_defs:
		var tab_id: DrawerTab = td[0]
		var btn := Button.new()
		btn.text = str(td[1])
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 56)
		btn.add_theme_font_size_override("font_size", 20)
		btn.pressed.connect(func() -> void: _select_tab(tab_id))
		tab_row.add_child(btn)
		_tab_buttons[tab_id] = btn

	# Buy-amount selector row (shown on Upgrades tab)
	_buy_mode_row = HBoxContainer.new()
	_buy_mode_row.add_theme_constant_override("separation", 8)
	drawer_vbox.add_child(_buy_mode_row)

	var buy_lbl := Label.new()
	buy_lbl.text = "Buy Amount:"
	buy_lbl.add_theme_font_size_override("font_size", 17)
	buy_lbl.add_theme_color_override("font_color", COLOR_MUTED)
	buy_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_buy_mode_row.add_child(buy_lbl)

	for mode_def in [[1, "1x"], [10, "10x"], [-1, "MAX"]]:
		var mode_val: int = mode_def[0]
		var mbtn := Button.new()
		mbtn.text = str(mode_def[1])
		mbtn.custom_minimum_size = Vector2(78, 42)
		mbtn.add_theme_font_size_override("font_size", 17)
		mbtn.pressed.connect(func() -> void: _set_buy_mode(mode_val))
		_buy_mode_row.add_child(mbtn)
		_buy_mode_buttons[mode_val] = mbtn

	# Scrollable content area
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	drawer_vbox.add_child(scroll)

	_list_container = VBoxContainer.new()
	_list_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_container.add_theme_constant_override("separation", 10)
	scroll.add_child(_list_container)

	_build_upgrade_cards()
	_build_recipe_cards()
	_build_roast_panel()
	_build_offline_modal()
	_set_buy_mode(1)


func _build_upgrade_cards() -> void:
	for u in GameState.upgrades:
		var uid: String = u["id"]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _make_box(COLOR_CARD, COLOR_CARD_BORDER, 14, 12))
		_list_container.add_child(card)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 12)
		card.add_child(hbox)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 3)
		hbox.add_child(info)

		var name_lbl := Label.new()
		name_lbl.text = str(u["name"])
		name_lbl.add_theme_font_size_override("font_size", 21)
		name_lbl.add_theme_color_override("font_color", COLOR_TEXT)
		info.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = str(u["description"])
		desc_lbl.add_theme_font_size_override("font_size", 16)
		desc_lbl.add_theme_color_override("font_color", COLOR_MUTED)
		info.add_child(desc_lbl)

		var buy_btn := Button.new()
		buy_btn.custom_minimum_size = Vector2(164, 62)
		buy_btn.add_theme_font_size_override("font_size", 18)
		_style_button(buy_btn, COLOR_ACCENT, COLOR_ACCENT_BRIGHT)
		buy_btn.pressed.connect(func() -> void: _on_buy_upgrade(uid))
		hbox.add_child(buy_btn)

		_upgrade_rows[uid] = {
			"card": card,
			"name_lbl": name_lbl,
			"buy_btn": buy_btn,
		}


func _build_recipe_cards() -> void:
	for r in GameState.recipes:
		var rid: String = r["id"]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _make_box(COLOR_CARD, COLOR_CARD_BORDER, 14, 12))
		_list_container.add_child(card)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 12)
		card.add_child(hbox)

		var swatch := ColorRect.new()
		swatch.color = r["accent"]
		swatch.custom_minimum_size = Vector2(14, 54)
		hbox.add_child(swatch)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 3)
		hbox.add_child(info)

		var name_lbl := Label.new()
		name_lbl.text = "%s  ($%s base)" % [str(r["name"]), GameState.format_number(float(r["base_value"]))]
		name_lbl.add_theme_font_size_override("font_size", 20)
		name_lbl.add_theme_color_override("font_color", COLOR_TEXT)
		info.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = str(r["description"])
		desc_lbl.add_theme_font_size_override("font_size", 15)
		desc_lbl.add_theme_color_override("font_color", COLOR_MUTED)
		info.add_child(desc_lbl)

		var action_btn := Button.new()
		action_btn.custom_minimum_size = Vector2(150, 62)
		action_btn.add_theme_font_size_override("font_size", 18)
		action_btn.pressed.connect(func() -> void: GameState.unlock_or_select_recipe(rid))
		hbox.add_child(action_btn)

		_recipe_rows[rid] = {
			"card": card,
			"action_btn": action_btn,
		}


func _build_roast_panel() -> void:
	_roast_panel = VBoxContainer.new()
	_roast_panel.add_theme_constant_override("separation", 14)
	_list_container.add_child(_roast_panel)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_box(COLOR_CARD, COLOR_CARD_BORDER, 14, 16))
	_roast_panel.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	card.add_child(vbox)

	var title := Label.new()
	title.text = "Golden Roast Prestige"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", COLOR_ACCENT_BRIGHT)
	vbox.add_child(title)

	_roast_info_label = Label.new()
	_roast_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_roast_info_label.add_theme_font_size_override("font_size", 18)
	_roast_info_label.add_theme_color_override("font_color", COLOR_TEXT)
	vbox.add_child(_roast_info_label)

	_roast_button = Button.new()
	_roast_button.custom_minimum_size = Vector2(0, 64)
	_roast_button.add_theme_font_size_override("font_size", 20)
	_style_button(_roast_button, COLOR_ACCENT, COLOR_ACCENT_BRIGHT)
	_roast_button.pressed.connect(func() -> void: GameState.perform_golden_roast())
	vbox.add_child(_roast_button)

	var stats_card := PanelContainer.new()
	stats_card.add_theme_stylebox_override("panel", _make_box(COLOR_CARD, COLOR_CARD_BORDER, 14, 16))
	_roast_panel.add_child(stats_card)

	var svbox := VBoxContainer.new()
	svbox.add_theme_constant_override("separation", 10)
	stats_card.add_child(svbox)

	_roast_stats_label = Label.new()
	_roast_stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_roast_stats_label.add_theme_font_size_override("font_size", 17)
	_roast_stats_label.add_theme_color_override("font_color", COLOR_MUTED)
	svbox.add_child(_roast_stats_label)

	_reset_button = Button.new()
	_reset_button.text = "Reset Save Data"
	_reset_button.custom_minimum_size = Vector2(0, 50)
	_reset_button.add_theme_font_size_override("font_size", 17)
	_style_button(_reset_button, Color(0.55, 0.20, 0.16), Color(0.68, 0.26, 0.20))
	_reset_button.pressed.connect(_on_hard_reset_pressed)
	svbox.add_child(_reset_button)


func _build_offline_modal() -> void:
	_offline_overlay = ColorRect.new()
	_offline_overlay.color = Color(0.0, 0.0, 0.0, 0.72)
	_offline_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_offline_overlay.visible = false
	add_child(_offline_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_offline_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(540, 0)
	panel.add_theme_stylebox_override("panel", _make_box(COLOR_PANEL, COLOR_ACCENT, 18, 22))
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "Welcome Back, Barista!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", COLOR_ACCENT_BRIGHT)
	vbox.add_child(title)

	_offline_label = Label.new()
	_offline_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_offline_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_offline_label.add_theme_font_size_override("font_size", 20)
	_offline_label.add_theme_color_override("font_color", COLOR_TEXT)
	vbox.add_child(_offline_label)

	var ok_btn := Button.new()
	ok_btn.text = "Collect Tips"
	ok_btn.custom_minimum_size = Vector2(0, 60)
	ok_btn.add_theme_font_size_override("font_size", 20)
	_style_button(ok_btn, COLOR_GREEN, COLOR_GREEN.lightened(0.12))
	ok_btn.pressed.connect(func() -> void: _offline_overlay.visible = false)
	vbox.add_child(ok_btn)


func _show_offline_modal(amount: float, elapsed_seconds: float) -> void:
	var mins := int(elapsed_seconds / 60.0)
	var time_text := "%d min" % mins if mins > 0 else "%d sec" % int(elapsed_seconds)
	_offline_label.text = "While you were away (%s), your cafe brewed %s in offline earnings!" % [
		time_text,
		GameState.format_coins(amount),
	]
	_offline_overlay.visible = true


func _select_tab(tab: DrawerTab) -> void:
	_current_tab = tab
	_reset_confirm_pending = false
	_reset_button.text = "Reset Save Data"

	for t_id in _tab_buttons.keys():
		var btn: Button = _tab_buttons[t_id]
		if t_id == tab:
			_style_button(btn, COLOR_ACCENT, COLOR_ACCENT_BRIGHT)
		else:
			_style_button(btn, COLOR_CARD, COLOR_CARD.lightened(0.1))

	_buy_mode_row.visible = (tab == DrawerTab.UPGRADES)
	for row in _upgrade_rows.values():
		row["card"].visible = (tab == DrawerTab.UPGRADES)
	for row in _recipe_rows.values():
		row["card"].visible = (tab == DrawerTab.MENU)
	_roast_panel.visible = (tab == DrawerTab.ROAST)

	_refresh_ui()


func _set_buy_mode(mode: int) -> void:
	_buy_mode = mode
	for m in _buy_mode_buttons.keys():
		var btn: Button = _buy_mode_buttons[m]
		if m == mode:
			_style_button(btn, COLOR_ACCENT, COLOR_ACCENT_BRIGHT)
		else:
			_style_button(btn, COLOR_CARD, COLOR_CARD.lightened(0.1))
	_refresh_ui()


func _on_buy_upgrade(upgrade_id: String) -> void:
	var count := _buy_mode
	if _buy_mode == -1:
		count = maxi(1, GameState.get_max_affordable_upgrade_count(upgrade_id))
	GameState.buy_upgrade(upgrade_id, count)


func _on_claim_order_pressed() -> void:
	GameState.claim_order_reward()


func _on_hard_reset_pressed() -> void:
	if not _reset_confirm_pending:
		_reset_confirm_pending = true
		_reset_button.text = "Tap Again to Confirm Reset"
		return
	_reset_confirm_pending = false
	_reset_button.text = "Reset Save Data"
	GameState.hard_reset()


func _refresh_dynamic_hud() -> void:
	_coins_label.text = GameState.format_coins(GameState.coins)
	_cps_label.text = "%s / sec" % GameState.format_coins(GameState.get_coins_per_second())
	_beans_label.text = "Beans: %d (+%d%%)" % [
		GameState.golden_beans,
		int(round(float(GameState.golden_beans) * GameState.BEAN_MULTIPLIER_BONUS * 100.0)),
	]
	_flow_bar.value = GameState.flow_meter
	_flow_label.text = "Flow %.1fx" % GameState.get_flow_multiplier()
	_refresh_active_tab_buttons()


func _refresh_order_ui() -> void:
	var order := GameState.current_order
	if order.is_empty():
		return
	var customer := str(order.get("customer", "Guest"))
	var prog := int(order.get("progress_cups", 0))
	var target := maxi(1, int(order.get("target_cups", 10)))
	var reward := float(order.get("reward", 25.0))
	var ready := bool(order.get("ready", false))

	_order_label.text = "%s's Order: %d / %d cups  (+%s)" % [
		customer,
		prog,
		target,
		GameState.format_coins(reward),
	]
	_order_bar.max_value = float(target)
	_order_bar.value = float(prog)
	_order_claim_btn.disabled = not ready
	_order_claim_btn.text = "Claim!" if ready else "Brewing..."


func _refresh_ui() -> void:
	_refresh_dynamic_hud()
	_refresh_order_ui()


func _refresh_active_tab_buttons() -> void:
	if _current_tab == DrawerTab.UPGRADES:
		for u in GameState.upgrades:
			var uid: String = u["id"]
			var row: Dictionary = _upgrade_rows[uid]
			var level := GameState.get_upgrade_level(uid)
			row["name_lbl"].text = "%s  Lv.%d" % [str(u["name"]), level]

			var count := _buy_mode
			if _buy_mode == -1:
				count = maxi(1, GameState.get_max_affordable_upgrade_count(uid))
			var cost := GameState.get_upgrade_cost(uid, count)
			var can_afford := GameState.coins + 0.0001 >= cost
			var btn: Button = row["buy_btn"]
			btn.text = "Buy +%d\n%s" % [count, GameState.format_coins(cost)]
			btn.disabled = not can_afford

	elif _current_tab == DrawerTab.MENU:
		for r in GameState.recipes:
			var rid: String = r["id"]
			var row: Dictionary = _recipe_rows[rid]
			var btn: Button = row["action_btn"]
			if GameState.is_recipe_unlocked(rid):
				if GameState.active_recipe_id == rid:
					btn.text = "Serving"
					btn.disabled = true
					_style_button(btn, COLOR_GREEN, COLOR_GREEN, COLOR_GREEN.darkened(0.12))
				else:
					btn.text = "Serve"
					btn.disabled = false
					_style_button(btn, COLOR_ACCENT, COLOR_ACCENT_BRIGHT)
			else:
				var cost: float = float(r["unlock_cost"])
				btn.text = "Unlock\n%s" % GameState.format_coins(cost)
				btn.disabled = GameState.coins + 0.0001 < cost
				_style_button(btn, COLOR_ACCENT, COLOR_ACCENT_BRIGHT)

	elif _current_tab == DrawerTab.ROAST:
		var pending := GameState.get_pending_golden_beans()
		var next_bean_coins := GameState.PRESTIGE_BASE_COINS * pow(float(pending + 1), 2.0)
		_roast_info_label.text = (
			"Reset your cafe coins, upgrades, and menu to roast Golden Beans.\n"
			+ "Each Golden Bean grants +20%% permanent revenue!\n\n"
			+ "Run Earned: %s\n"
			+ "Pending Beans: +%d  (next bean at %s)"
		) % [
			GameState.format_coins(GameState.total_coins_earned),
			pending,
			GameState.format_coins(next_bean_coins),
		]
		_roast_button.disabled = pending <= 0
		_roast_button.text = "Golden Roast (+%d Beans)" % pending if pending > 0 else "Earn $2.50K to Roast"

		_roast_stats_label.text = (
			"Lifetime Stats\n"
			+ "• Cups Brewed: %s\n"
			+ "• Lifetime Coins: %s\n"
			+ "• Orders Served: %d\n"
			+ "• Total Roasts: %d"
		) % [
			GameState.format_number(float(GameState.lifetime_cups_brewed)),
			GameState.format_coins(GameState.lifetime_coins_earned),
			GameState.orders_completed,
			GameState.total_roasts,
		]
