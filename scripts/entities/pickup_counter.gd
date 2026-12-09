class_name PickupCounter
extends Node2D

@export var counter_size: Vector2 = Vector2(220, 74)


func _ready() -> void:
	GameState.stock_changed.connect(_on_stock_changed)
	GameState.upgrade_purchased.connect(_on_upgrade_purchased)
	GameState.state_reset.connect(queue_redraw)
	queue_redraw()


func _on_stock_changed(_item_id: String, _new_count: int) -> void:
	queue_redraw()


func _on_upgrade_purchased(_upgrade_id: String, _new_level: int) -> void:
	queue_redraw()


func _draw() -> void:
	var half: Vector2 = counter_size * 0.5
	# Shadow
	draw_rect(Rect2(-half + Vector2(5, 6), counter_size), Color(0.08, 0.05, 0.04, 0.42), true)
	# Wooden counter top
	draw_rect(Rect2(-half, counter_size), Color(0.56, 0.38, 0.25), true)
	draw_rect(Rect2(-half, counter_size), Color(0.24, 0.15, 0.10), false, 2.5)
	draw_rect(Rect2(-half + Vector2(4, 4), counter_size - Vector2(8, 8)), Color(0.64, 0.45, 0.31), false, 1.5)

	# Draw cups currently on the counter
	var cups: Array[String] = []
	for item_id in GameState.menu_items.keys():
		var count: int = GameState.get_item_stock(item_id)
		for _i in range(count):
			cups.append(item_id)

	var max_visible: int = mini(cups.size(), 18)
	var cols: int = 9
	for i in range(max_visible):
		var item: MenuItemData = GameState.menu_items[cups[i]]
		var col: int = i % cols
		var row: int = i / cols
		var cx: float = -half.x + 22.0 + float(col) * 22.0
		var cy: float = -half.y + 24.0 + float(row) * 24.0
		# Cup body
		draw_rect(Rect2(Vector2(cx - 7, cy - 6), Vector2(14, 15)), item.cup_color, true)
		# Lid / foam top
		draw_rect(Rect2(Vector2(cx - 8, cy - 9), Vector2(16, 4)), item.accent_color, true)
		# Cup outline
		draw_rect(Rect2(Vector2(cx - 7, cy - 6), Vector2(14, 15)), Color(0.15, 0.10, 0.08), false, 1.2)

	# Title & Capacity label
	var font: Font = ThemeDB.fallback_font
	var cap_text: String = "PICKUP COUNTER  %d / %d" % [GameState.get_total_stock(), GameState.get_shelf_capacity()]
	draw_string(font, Vector2(-half.x + 10.0, half.y + 18.0), cap_text, HORIZONTAL_ALIGNMENT_LEFT, counter_size.x, 13, Color(0.95, 0.89, 0.80))
