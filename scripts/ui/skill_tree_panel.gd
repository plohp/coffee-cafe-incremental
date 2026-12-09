class_name SkillTreePanel
extends Control

signal closed()

const NODE_SIZE: Vector2 = Vector2(184, 78)

var _canvas: Control
var _nodes_layer: Control
var _node_buttons: Dictionary = {} # upgrade_id -> Button
var _pan_offset: Vector2 = Vector2.ZERO
var _is_dragging: bool = false
var _last_mouse_pos: Vector2 = Vector2.ZERO

var _money_label: Label
var _detail_title: Label
var _detail_desc: Label
var _detail_meta: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()

	GameState.money_changed.connect(_on_state_changed)
	GameState.upgrade_purchased.connect(_on_upgrade_purchased)
	GameState.state_reset.connect(_refresh_all_nodes)
	_refresh_all_nodes()


func open_tree() -> void:
	visible = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_refresh_all_nodes()
	_layout_nodes()
	_canvas.queue_redraw()


func close_tree() -> void:
	visible = false
	_is_dragging = false
	closed.emit()


func _build_ui() -> void:
	# Dimmed background
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.11, 0.08, 0.07, 0.95)
	add_child(bg)

	# Interactive pannable canvas for lines + nodes
	_canvas = Control.new()
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.clip_contents = true
	_canvas.draw.connect(_on_canvas_draw)
	_canvas.gui_input.connect(_on_canvas_gui_input)
	add_child(_canvas)

	_nodes_layer = Control.new()
	_nodes_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_nodes_layer.mouse_filter = Control.MOUSE_FILTER_PASS
	_canvas.add_child(_nodes_layer)

	# Create a button for every registered upgrade
	for upg_id in GameState.upgrades.keys():
		var btn := Button.new()
		btn.custom_minimum_size = NODE_SIZE
		btn.size = NODE_SIZE
		btn.focus_mode = Control.FOCUS_NONE
		btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.pressed.connect(_on_node_pressed.bind(upg_id))
		btn.mouse_entered.connect(_on_node_hovered.bind(upg_id))
		_nodes_layer.add_child(btn)
		_node_buttons[upg_id] = btn

	# Top header bar
	var header := PanelContainer.new()
	header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	header.custom_minimum_size = Vector2(0, 56)
	var header_style := StyleBoxFlat.new()
	header_style.bg_color = Color(0.18, 0.13, 0.11, 0.96)
	header_style.border_width_bottom = 2
	header_style.border_color = Color(0.45, 0.32, 0.24)
	header.add_theme_stylebox_override("panel", header_style)
	add_child(header)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 18)
	hbox.offset_left = 18
	hbox.offset_right = -18
	header.add_child(hbox)

	var title := Label.new()
	title.text = "  CAFE SKILL TREE  (Drag to Pan)"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.97, 0.91, 0.80))
	hbox.add_child(title)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(spacer)

	_money_label = Label.new()
	_money_label.add_theme_font_size_override("font_size", 20)
	_money_label.add_theme_color_override("font_color", Color(0.98, 0.84, 0.42))
	hbox.add_child(_money_label)

	var recenter_btn := Button.new()
	recenter_btn.text = "Recenter"
	recenter_btn.focus_mode = Control.FOCUS_NONE
	recenter_btn.pressed.connect(_recenter_view)
	hbox.add_child(recenter_btn)

	var close_btn := Button.new()
	close_btn.text = "Back to Cafe [Tab]"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.pressed.connect(close_tree)
	hbox.add_child(close_btn)

	# Bottom info bar
	var footer := PanelContainer.new()
	footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_top = -78
	var footer_style := StyleBoxFlat.new()
	footer_style.bg_color = Color(0.18, 0.13, 0.11, 0.96)
	footer_style.border_width_top = 2
	footer_style.border_color = Color(0.45, 0.32, 0.24)
	footer.add_theme_stylebox_override("panel", footer_style)
	add_child(footer)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	footer.add_child(margin)

	var vbox := VBoxContainer.new()
	margin.add_child(vbox)

	var top_row := HBoxContainer.new()
	vbox.add_child(top_row)

	_detail_title = Label.new()
	_detail_title.text = "Hover an upgrade node to inspect details"
	_detail_title.add_theme_font_size_override("font_size", 17)
	_detail_title.add_theme_color_override("font_color", Color(0.98, 0.90, 0.76))
	top_row.add_child(_detail_title)

	var f_spacer := Control.new()
	f_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(f_spacer)

	_detail_meta = Label.new()
	_detail_meta.add_theme_font_size_override("font_size", 15)
	_detail_meta.add_theme_color_override("font_color", Color(0.96, 0.80, 0.42))
	top_row.add_child(_detail_meta)

	_detail_desc = Label.new()
	_detail_desc.text = "Buy upgrades to unlock new drinks, hire staff, and boost your cafe."
	_detail_desc.add_theme_font_size_override("font_size", 14)
	_detail_desc.add_theme_color_override("font_color", Color(0.82, 0.76, 0.69))
	vbox.add_child(_detail_desc)

	_layout_nodes()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _canvas != null:
		_layout_nodes()
		_canvas.queue_redraw()


func _recenter_view() -> void:
	_pan_offset = Vector2.ZERO
	_layout_nodes()
	_canvas.queue_redraw()


func _get_tree_origin() -> Vector2:
	return size * 0.5 + Vector2(0, 8) + _pan_offset


func _layout_nodes() -> void:
	var origin: Vector2 = _get_tree_origin()
	for upg_id in _node_buttons.keys():
		var upg: UpgradeData = GameState.upgrades[upg_id]
		var btn: Button = _node_buttons[upg_id]
		btn.position = origin + upg.tree_pos - NODE_SIZE * 0.5


func _on_canvas_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_MIDDLE or mb.button_index == MOUSE_BUTTON_RIGHT:
			_is_dragging = mb.pressed
			_last_mouse_pos = mb.position
	elif event is InputEventMouseMotion and _is_dragging:
		var mm: InputEventMouseMotion = event
		var delta_pos: Vector2 = mm.position - _last_mouse_pos
		_last_mouse_pos = mm.position
		_pan_offset += delta_pos
		_pan_offset.x = clampf(_pan_offset.x, -450.0, 450.0)
		_pan_offset.y = clampf(_pan_offset.y, -350.0, 350.0)
		_layout_nodes()
		_canvas.queue_redraw()


func _on_canvas_draw() -> void:
	var origin: Vector2 = _get_tree_origin()

	# Subtle background grid
	var grid_step: float = 48.0
	var gx: float = fmod(origin.x, grid_step)
	while gx < size.x:
		_canvas.draw_line(Vector2(gx, 0), Vector2(gx, size.y), Color(1, 1, 1, 0.03), 1.0)
		gx += grid_step
	var gy: float = fmod(origin.y, grid_step)
	while gy < size.y:
		_canvas.draw_line(Vector2(0, gy), Vector2(size.x, gy), Color(1, 1, 1, 0.03), 1.0)
		gy += grid_step

	# Connection lines between prerequisites and child upgrades
	for upg_id in GameState.upgrades.keys():
		var upg: UpgradeData = GameState.upgrades[upg_id]
		var to_pos: Vector2 = origin + upg.tree_pos
		var child_unlocked: bool = GameState.is_upgrade_unlocked(upg_id)
		var child_bought: bool = GameState.get_upgrade_level(upg_id) > 0

		for req_id in upg.requires:
			var req_upg: UpgradeData = GameState.upgrades.get(req_id)
			if req_upg == null:
				continue
			var from_pos: Vector2 = origin + req_upg.tree_pos
			var line_col: Color = Color(0.32, 0.25, 0.22, 0.65)
			var width: float = 3.0
			if child_bought:
				line_col = Color(0.55, 0.82, 0.50, 0.95)
				width = 4.5
			elif child_unlocked:
				line_col = Color(0.95, 0.78, 0.36, 0.85)
				width = 4.0
			_canvas.draw_line(from_pos, to_pos, line_col, width, true)


func _on_node_pressed(upgrade_id: String) -> void:
	if GameState.buy_upgrade(upgrade_id):
		_on_node_hovered(upgrade_id)


func _on_node_hovered(upgrade_id: String) -> void:
	var upg: UpgradeData = GameState.upgrades.get(upgrade_id)
	if upg == null:
		return
	var lvl: int = GameState.get_upgrade_level(upgrade_id)
	var unlocked: bool = GameState.is_upgrade_unlocked(upgrade_id)
	var maxed: bool = GameState.is_upgrade_maxed(upgrade_id)

	_detail_title.text = upg.title
	_detail_desc.text = upg.description
	if not unlocked:
		_detail_meta.text = "LOCKED (Buy connected prerequisite first)"
	elif maxed:
		_detail_meta.text = "MAXED (%d/%d)" % [lvl, upg.max_level]
	else:
		_detail_meta.text = "Level %d/%d  |  Cost: %s" % [lvl, upg.max_level, GameState.format_money(GameState.get_upgrade_cost(upgrade_id))]


func _on_state_changed(_val: float) -> void:
	if visible:
		_refresh_all_nodes()


func _on_upgrade_purchased(_id: String, _lvl: int) -> void:
	_refresh_all_nodes()
	_canvas.queue_redraw()


func _refresh_all_nodes() -> void:
	if _money_label != null:
		_money_label.text = "Cash: %s" % GameState.format_money(GameState.money)

	for upg_id in _node_buttons.keys():
		var upg: UpgradeData = GameState.upgrades[upg_id]
		var btn: Button = _node_buttons[upg_id]
		var lvl: int = GameState.get_upgrade_level(upg_id)
		var unlocked: bool = GameState.is_upgrade_unlocked(upg_id)
		var maxed: bool = GameState.is_upgrade_maxed(upg_id)
		var affordable: bool = GameState.can_buy_upgrade(upg_id)

		if not unlocked:
			btn.text = "???\n(Locked)"
			btn.disabled = true
			_style_node_button(btn, Color(0.18, 0.14, 0.13), Color(0.30, 0.24, 0.22), Color(0.55, 0.48, 0.45))
		elif maxed:
			btn.text = "%s\nMAX (%d/%d)" % [upg.title, lvl, upg.max_level]
			btn.disabled = true
			_style_node_button(btn, Color(0.20, 0.34, 0.22), Color(0.52, 0.82, 0.48), Color(0.90, 0.98, 0.88))
		else:
			var cost_str: String = GameState.format_money(GameState.get_upgrade_cost(upg_id))
			btn.text = "%s\nLv %d/%d  •  %s" % [upg.title, lvl, upg.max_level, cost_str]
			btn.disabled = not affordable
			if affordable:
				_style_node_button(btn, Color(0.32, 0.23, 0.16), Color(0.98, 0.82, 0.36), Color(1.0, 0.97, 0.90))
			else:
				_style_node_button(btn, Color(0.24, 0.18, 0.15), upg.accent_color.darkened(0.35), Color(0.76, 0.70, 0.64))

	_layout_nodes()


func _style_node_button(btn: Button, bg: Color, border: Color, text_col: Color) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = bg
	normal.border_color = border
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(8)
	normal.content_margin_left = 8
	normal.content_margin_right = 8
	normal.content_margin_top = 6
	normal.content_margin_bottom = 6

	var hover := normal.duplicate()
	hover.bg_color = bg.lightened(0.12)
	hover.border_color = border.lightened(0.15)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_stylebox_override("disabled", normal)
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	btn.add_theme_color_override("font_disabled_color", text_col)
	btn.add_theme_font_size_override("font_size", 13)
