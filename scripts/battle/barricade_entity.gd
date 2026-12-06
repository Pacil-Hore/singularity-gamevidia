class_name BarricadeEntity
extends StaticBody2D
## Temporary 3x3 ink barricade spawned by the Box spell stencil (B-10).

@export var box_color: Color = Color(0.06, 0.06, 0.08, 0.95)
@export var fill_color: Color = Color(0.06, 0.06, 0.08, 0.14)

@onready var hp_bar_back: ColorRect = $HPBarBack
@onready var hp_bar_fill: ColorRect = $HPBarFill

var max_hp: float = 75.0
var current_hp: float = 75.0
var time_remaining: float = 10.0
var box_size_px: Vector2 = Vector2(48.0, 48.0)


func _ready() -> void:
	add_to_group("barricades")
	_update_hp_bar()
	queue_redraw()


func setup(p_hp: float, p_duration: float, p_size_px: Vector2 = Vector2(48.0, 48.0)) -> void:
	max_hp = maxf(1.0, p_hp)
	current_hp = max_hp
	time_remaining = maxf(1.0, p_duration)
	box_size_px = p_size_px
	if is_node_ready():
		_update_hp_bar()
		queue_redraw()


func _process(delta: float) -> void:
	time_remaining -= delta
	if time_remaining <= 0.0:
		queue_free()


func take_damage(amount: float) -> void:
	if amount <= 0.0 or current_hp <= 0.0:
		return
	current_hp = maxf(0.0, current_hp - amount)
	_update_hp_bar()
	if current_hp <= 0.0:
		EventBus.sfx_requested.emit(&"barricade_break")
		queue_free()


func _draw() -> void:
	var half := box_size_px * 0.5
	var rect := Rect2(-half, box_size_px)
	draw_rect(rect, fill_color, true)
	draw_rect(rect, box_color, false, 3.0)
	draw_line(-half, half, box_color, 1.5)
	draw_line(Vector2(-half.x, half.y), Vector2(half.x, -half.y), box_color, 1.5)


func _update_hp_bar() -> void:
	if hp_bar_back == null or hp_bar_fill == null:
		return
	var ratio := clampf(current_hp / maxf(1.0, max_hp), 0.0, 1.0)
	var bar_w := box_size_px.x
	hp_bar_back.size = Vector2(bar_w, 4.0)
	hp_bar_back.position = Vector2(-bar_w * 0.5, -box_size_px.y * 0.5 - 9.0)
	hp_bar_fill.size = Vector2(maxf(0.0, (bar_w - 2.0) * ratio), 2.0)
	hp_bar_fill.position = hp_bar_back.position + Vector2(1.0, 1.0)
