class_name Health
extends Node
## Hit points component used by the player and props. Bots manage HP in BotBase
## (they need weakpoint/shield logic), but may still use this for simple cases.

signal damaged(amount: float, info: Dictionary)
signal died(info: Dictionary)

var max_hp := 100.0
var hp := 100.0
var alive := true


func setup(hp_max: float) -> void:
	max_hp = hp_max
	hp = hp_max
	alive = true


func apply_damage(amount: float, info: Dictionary = {}) -> float:
	if not alive or amount <= 0.0:
		return 0.0
	var dealt := minf(amount, hp)
	hp -= amount
	damaged.emit(amount, info)
	if hp <= 0.0:
		hp = 0.0
		alive = false
		died.emit(info)
	return dealt


func heal(amount: float) -> float:
	if not alive:
		return 0.0
	var before := hp
	hp = minf(max_hp, hp + amount)
	return hp - before


func fraction() -> float:
	return clampf(hp / maxf(max_hp, 0.001), 0.0, 1.0)
