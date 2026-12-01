class_name InkManager
extends Node
## Manages the unified ink currency pool for a stage (E-01).
## 1 pixel = balance.ink_per_pixel; prep-session erases refund 100%.

signal ink_changed(new_amount: int, delta: int)

@export var starting_ink: int = 12

var ink: int = 0


func _ready() -> void:
	reset(starting_ink)


## Resets ink to amount (or starting_ink if amount < 0).
func reset(amount: int = -1) -> void:
	var target := starting_ink if amount < 0 else maxi(0, amount)
	var delta := target - ink
	ink = target
	_emit_changed(delta)


func get_pixel_cost() -> int:
	if DataRegistry != null and DataRegistry.balance != null:
		return DataRegistry.balance.ink_per_pixel
	return 1


func get_recycle_refund(pixel_count: int) -> int:
	var ratio := 0.5
	if DataRegistry != null and DataRegistry.balance != null:
		ratio = DataRegistry.balance.recycle_refund_ratio
	return floori(float(maxi(0, pixel_count)) * ratio)


func can_afford(cost: int) -> bool:
	return cost <= 0 or ink >= cost


func spend(cost: int) -> bool:
	if cost <= 0:
		return true
	if ink < cost:
		return false
	ink -= cost
	_emit_changed(-cost)
	return true


func add(amount: int) -> void:
	if amount <= 0:
		return
	ink += amount
	_emit_changed(amount)


func _emit_changed(delta: int) -> void:
	ink_changed.emit(ink, delta)
	if EventBus != null:
		EventBus.ink_changed.emit(ink, delta)
