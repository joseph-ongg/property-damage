## Fire contact sensor with lingering burn damage.
class_name GameplayFireHazard
extends Node

signal touched_fire

@export var enabled: bool = false
@export var damage_interval: float = 1.0
@export var feet_inset: float = 7.0
@export var burn_duration: float = 5.0

var _burn_remaining: float = 0.0
var _damage_elapsed: float = 0.0


func tick(delta: float, bridge: GameplayFireBridge, player: CharacterBody2D) -> void:
	if not enabled or bridge == null or damage_interval <= 0.0:
		reset()
		return

	var in_fire := bridge.is_burning_world(_feet_world(player))

	if in_fire:
		_burn_remaining = burn_duration

	if _burn_remaining <= 0.0:
		return

	var active_time := delta

	if not in_fire:
		active_time = minf(delta, _burn_remaining)
		_burn_remaining = maxf(0.0, _burn_remaining - delta)

	_damage_elapsed += active_time

	while _damage_elapsed >= damage_interval or is_equal_approx(_damage_elapsed, damage_interval):
		_damage_elapsed = maxf(0.0, _damage_elapsed - damage_interval)
		touched_fire.emit()

	if _burn_remaining <= 0.0:
		_damage_elapsed = 0.0


## True while in fire or while after-burn damage is still pending.
func is_burning() -> bool:
	return enabled and _burn_remaining > 0.0


func reset() -> void:
	_burn_remaining = 0.0
	_damage_elapsed = 0.0


func _feet_world(player: CharacterBody2D) -> Vector2:
	var c := player.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if c != null and c.shape is RectangleShape2D:
		var half := (c.shape as RectangleShape2D).size.y * absf(c.global_scale.y) * 0.5
		return Vector2(player.global_position.x, c.global_position.y + half - feet_inset)
	return player.global_position + Vector2(0, 13)
