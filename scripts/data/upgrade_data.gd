class_name UpgradeData
extends Resource

@export var id: String = ""
@export var title: String = ""
@export var description: String = ""
@export var base_cost: float = 10.0
@export var cost_growth: float = 1.65
@export var max_level: int = 5
@export var requires: PackedStringArray = PackedStringArray()
@export var tree_pos: Vector2 = Vector2.ZERO
@export var effect_type: String = ""
@export var effect_value: float = 0.0
@export var target_id: String = ""
@export var accent_color: Color = Color(0.84, 0.62, 0.36)
