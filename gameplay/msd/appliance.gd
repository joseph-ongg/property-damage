## Appliance controls and visuals; durability comes from the shared item base.
class_name GameplayAppliance
extends GameplayInteractableItem

enum Device { FRIDGE, FAN, AC, COMPUTER }
signal state_changed(device: int, state: bool, player_index: int)

signal vanished(device: int)

# These pixel sprites were cropped from the Art subteam's furniture sheet in
# the shared MidSem deck, not generated. Physics and interaction stay as-is.
const TEAM_FRIDGE: Texture2D = preload("res://gameplay/msd/art/team_fridge.png")
const TEAM_AC: Texture2D = preload("res://gameplay/msd/art/team_ac.png")
const TEAM_MONITOR: Texture2D = preload("res://gameplay/msd/art/team_monitor.png")

# Original procedural fan pixel layers; this is Gameplay-owned fallback art,
# NOT an Art Team sprite. Override them in the Inspector during handoff.
const FAN_REAR: Texture2D = preload("res://gameplay/props/fan/sprites/rear.png")
const FAN_FRONT: Texture2D = preload("res://gameplay/props/fan/sprites/front.png")
const FAN_BLADES: Array[Texture2D] = [
	preload("res://gameplay/props/fan/sprites/blade_0.png"),
	preload("res://gameplay/props/fan/sprites/blade_1.png"),
	preload("res://gameplay/props/fan/sprites/blade_2.png"),
	preload("res://gameplay/props/fan/sprites/blade_3.png"),
	preload("res://gameplay/props/fan/sprites/blade_4.png"),
	preload("res://gameplay/props/fan/sprites/blade_5.png"),
]
const FAN_RECT := Rect2(-24, -31, 48, 56)


# Source-proportional rectangles, aligned with the 1-way fridge top and floor.
# Other teams may replace the PNGs without changing the interaction physics.
const FRIDGE_RENDER_RECT := Rect2(-45, -128, 90, 154)
const AC_RENDER_RECT := Rect2(-54, -146, 108, 33)
const MONITOR_RENDER_RECT := Rect2(-25, -32, 50, 39)

@export var device: Device = Device.FRIDGE
@export var use_device_defaults: bool = true
@export var interaction_radius: float = 78.0
@export var effect_radius: float = 130.0
@export var wind_acceleration: float = -420.0
# The fan's air stream is a one-sided LOCAL rectangle anchored at its pivot.
# Its x range is [-effect_radius, 0] when left-facing; the area behind the
# fan NEVER applies suction. These limits include floor-level players.
@export_range(1.0, 200.0, 1.0) var fan_wind_height_above: float = 65.0
@export_range(1.0, 200.0, 1.0) var fan_wind_height_below: float = 112.0
# Team handoff: scene placement/Art assets are Inspector overrides; the
# Simulation team may use the stable id and explicit power setter below.
# Simulation still owns grid fire state; item HP is local Gameplay state.
@export var simulation_id: String = "living_room_fan_01"
@export var fan_facing_left: bool = true
# Public Simulation handoff. Both devices produce local airflow; the room
# converts their active, fire-adjacent regions into upstream grid wind fields.
@export_range(0.0, 1.0, 0.05) var fan_fire_wind_strength: float = 0.7
@export var ac_facing_left: bool = true
@export_range(0.0, 1.0, 0.05) var ac_fire_wind_strength: float = 0.45
@export_range(1.0, 20.0, 0.5) var fan_animation_fps: float = 10.0
@export var fan_sprite_offset: Vector2 = Vector2.ZERO
@export var fan_rear_override: Texture2D
@export var fan_front_override: Texture2D
@export var fan_blade_override: SpriteFrames

@export_range(0.25, 1.0, 0.05) var cold_speed_scale: float = 0.45  # 开启后区域内速度约为 45%。 / While the AC is on, nearby movement targets 45% of normal speed.
# Fan plug state is not yet exposed by Gameplay interaction. This remains an
# explicit adapter limitation; fire wind stays off while plug state is false.
@export var fan_plugged_in: bool = false
# AC fire wind currently uses switched_on, a downward direction, and the
# existing circular effect_radius. Its direction/range are adapter defaults.
@export var ac_fire_wind_enabled: bool = true
var simulation_fire_wind_enabled: bool = true

@export var char_vanish_delay: float = 1.5  # computer only
var gone: bool = false
var _char_age: float = 0.0

var switched_on: bool = false
var charred: bool = false
var _clock: float = 0.0


func _ready() -> void:
	item_name = device_name()
	if use_device_defaults:
		_apply_device_defaults()
	super._ready()
	destroyed.connect(_on_destroyed)


func _apply_device_defaults() -> void:
	match device:
		Device.FRIDGE:
			max_hp = INF
			hit_size = FRIDGE_RENDER_RECT.size
			hit_offset = FRIDGE_RENDER_RECT.get_center()
		Device.FAN:
			max_hp = 10.0
			hit_size = FAN_RECT.size
			hit_offset = FAN_RECT.get_center()
		Device.AC:
			max_hp = 10.0
			hit_size = AC_RENDER_RECT.size
			hit_offset = AC_RENDER_RECT.get_center()
		Device.COMPUTER:
			max_hp = 7.0
			hit_size = MONITOR_RENDER_RECT.size
			hit_offset = MONITOR_RENDER_RECT.get_center()


func _on_destroyed(_source_player: int) -> void:
	var was_powered := switched_on
	charred = true
	switched_on = false
	if was_powered:
		state_changed.emit(int(device), false, -1)
	queue_redraw()


func vanish() -> void:
	if gone:
		return
	gone = true
	switched_on = false
	charred = true  # reuses every existing "unusable" check
	state_changed.emit(int(device), false, -1)
	vanished.emit(device)
	queue_redraw()

# The fan is drawn on the table; its node origin is above a standing player's
# interaction height. Use the base/control point, not the artwork's origin.
func interaction_point() -> Vector2:
	if device == Device.FAN:
		return global_position + Vector2(0.0, 24.0)
	return global_position


func can_interact(player: GameplayPlayer) -> bool:
	return not destroyed_item and is_instance_valid(player) and interaction_point().distance_to(player.global_position) <= interaction_radius and GameplayInteractionLOS.has_path(player, interaction_point())


func interact(player: GameplayPlayer) -> bool:
	if not can_interact(player):
		return false
	if device == Device.FAN:
		set_fan_power(not switched_on, player.player_index)
	elif device == Device.AC:
		set_ac_power(not switched_on, player.player_index)
	else:
		switched_on = not switched_on
		state_changed.emit(int(device), switched_on, player.player_index)
		queue_redraw()
	return true


# Stable, explicit Gameplay/Simulation handoff. Simulation can call this
# when it owns power state; -1 identifies an external rather than player input.
# Repeated assignments are idempotent and emit no duplicate state signal.
func set_fan_power(powered: bool, source_player_index: int = -1) -> void:
	if device != Device.FAN or switched_on == powered or gone:
		return
	if device != Device.FAN or switched_on == powered:
		return
	switched_on = powered
	state_changed.emit(int(device), switched_on, source_player_index)
	queue_redraw()

<<<<<<< HEAD
=======

## Stable external control: AC is now as accessible as Fan to Simulation.
func set_ac_power(powered: bool, source_player_index: int = -1) -> void:
	if device != Device.AC or switched_on == powered or (powered and (charred or destroyed_item)):
		return
	switched_on = powered
	state_changed.emit(int(device), switched_on, source_player_index)
	queue_redraw()


## Source-of-truth runtime API for Simulation. No second fire/wind store.
## In Godot grid coordinates +X is right, +Y is down. AC defaults left.
func simulation_wind_direction() -> Vector2:
	if device == Device.FAN:
		return Vector2.LEFT if fan_facing_left else Vector2.RIGHT
	if device == Device.AC:
		return Vector2.LEFT if ac_facing_left else Vector2.RIGHT
	return Vector2.ZERO


func simulation_wind_strength() -> float:
	if not switched_on or charred or destroyed_item:
		return 0.0
	match device:
		Device.FAN: return fan_fire_wind_strength
		Device.AC: return ac_fire_wind_strength
	return 0.0


func simulation_wind_contains(world_position: Vector2) -> bool:
	if device == Device.FAN:
		return fan_wind_contains(world_position)
	if device == Device.AC:
		return global_position.distance_to(world_position) <= effect_radius
	return false


func simulation_wind_state() -> Dictionary:
	return {
		"id": simulation_id,
		"device": device_name(),
		"powered": switched_on,
		"operational": not (charred or destroyed_item),
		"direction": simulation_wind_direction(),
		"strength": simulation_wind_strength(),
		"effect_radius": effect_radius,
	}


>>>>>>> suwen/game-ready
func fan_runtime_state() -> Dictionary:
	return {"id": simulation_id, "powered": switched_on,
		"plugged_in": fan_plugged_in, "operational": not charred, "facing_left": fan_facing_left,
		"effect_radius": effect_radius, "force_x": get_fan_force_x(),
		"wind_local_rect": fan_wind_local_rect()}


## Gameplay-to-Simulation wind adapter. The Simulation core only sees the
## stable three-method source contract in WindModel and never references this class.
func simulation_wind_is_active() -> bool:
	if not simulation_fire_wind_enabled:
		return false
	if charred or not switched_on:
		return false
	if device == Device.FAN:
		return fan_plugged_in
	if device == Device.AC:
		return ac_fire_wind_enabled
	return false


func simulation_wind_direction() -> Vector2:
	if device == Device.FAN:
		return Vector2.LEFT if fan_facing_left else Vector2.RIGHT
	if device == Device.AC:
		return Vector2.DOWN
	return Vector2.ZERO


func simulation_wind_contains(world_point: Vector2) -> bool:
	if device == Device.FAN:
		return fan_wind_contains(world_point)
	if device == Device.AC:
		return global_position.distance_to(world_point) <= effect_radius
	return false


func get_fan_force_x() -> float:
	return -absf(wind_acceleration) if fan_facing_left else absf(wind_acceleration)


func receive_spark(target: Vector2, player_index: int) -> bool:
	if device != Device.COMPUTER or destroyed_item or target.distance_to(global_position) > 49.0:
		return false
	charred = true
	switched_on = false
	take_damage(1.0, player_index)
	state_changed.emit(int(device), false, player_index)
	queue_redraw()
	return true


# Expose the spatial contract to Level Design and a future Simulation adapter.
# The rectangle is in FAN LOCAL coordinates and flips only along x.
func fan_wind_local_rect() -> Rect2:
	var min_x := -effect_radius if fan_facing_left else 0.0
	return Rect2(min_x, -fan_wind_height_above, effect_radius,
		fan_wind_height_above + fan_wind_height_below)


func fan_wind_contains(world_point: Vector2) -> bool:
	var p := to_local(world_point)
	if p.y < -fan_wind_height_above or p.y > fan_wind_height_below:
		return false
	if fan_facing_left:
		return p.x <= 0.0 and p.x >= -effect_radius
	return p.x >= 0.0 and p.x <= effect_radius


func applies_to(player: GameplayPlayer) -> bool:
	if not switched_on or charred or not is_instance_valid(player):
		return false
	if device == Device.FAN:
		return fan_wind_contains(player.global_position)
	# The air conditioner keeps its original radial chill zone.
	return global_position.distance_to(player.global_position) <= effect_radius


func device_name() -> String:
	match device:
		Device.FRIDGE: return "FRIDGE"
		Device.FAN: return "FAN"
		Device.AC: return "AIR CONDITIONER"
		Device.COMPUTER: return "COMPUTER"
	return "APPLIANCE"


func _process(delta: float) -> void:
	super._process(delta)
	_clock += delta
	if switched_on and device in [Device.FAN, Device.AC]:
		queue_redraw()


func _draw() -> void:
	if gone or ash_visual_transferred:
		return
	var gold := Color("e8ba79") if switched_on else Color("8f8985")
	match device:
		Device.FRIDGE:
			# Art-team fridge sprite fits the same world footprint as the old one.
			# Preserve the Art Team fridge's 106:182 proportions. Physical top
			# y344 and room floor y498 exactly match this drawing.
			draw_texture_rect(TEAM_FRIDGE, FRIDGE_RENDER_RECT, false)
			if switched_on:
				draw_rect(Rect2(-40, -110, 69, 96), Color("26333e"))
				draw_rect(Rect2(-39, -109, 67, 6), Color("909ca2"))
				draw_rect(Rect2(-37, -100, 64, 5), Color("6c7a80"))
				# 打开的冰箱用两层货架和小容器强调这是内部空间，不是一块黑洞。
				# Use shelves and containers to make an open fridge read as an interior.
				for shelf_y in [-69.0, -41.0]:
					draw_rect(Rect2(-34, shelf_y, 58, 3), Color("667882"))
					draw_rect(Rect2(-34, shelf_y - 3, 58, 2), Color("b4c4c0", 0.6))
				draw_rect(Rect2(-38, -84, 15, 13), Color("b5d7c3"))
				draw_rect(Rect2(-16, -82, 11, 11), Color("dfad83"))
				draw_rect(Rect2(0, -52, 21, 11), Color("b4c1d5"))
				draw_rect(Rect2(-38, -29, 22, 10), Color("759fb2"))
				draw_rect(Rect2(30, -110, 14, 97), Color("c5c5b9"))
				draw_rect(Rect2(33, -84, 3, 25), Color("737d83"))
			else:
				draw_rect(Rect2(31, -81, 4, 22), Color("626d78"))
		Device.FAN:
			# Three layered transparent pixel plates create a left-facing 3/4
			# view: rear housing/stand, spinning blades and near metal grille.
			# Keep this small and below actors: no collision/interaction changes.
			var rect := Rect2(FAN_RECT.position + fan_sprite_offset, FAN_RECT.size)
			if not fan_facing_left:
				draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1, 1))
			draw_texture_rect(fan_rear_override if fan_rear_override != null else FAN_REAR, rect, false)
			var frame := 0
			var blade: Texture2D = null
			if fan_blade_override != null and fan_blade_override.has_animation("spin") and fan_blade_override.get_frame_count("spin") > 0:
				var count: int = fan_blade_override.get_frame_count("spin")
				frame = posmod(int(_clock * fan_animation_fps), count) if switched_on else 0
				blade = fan_blade_override.get_frame_texture("spin", frame)
			else:
				frame = posmod(int(_clock * fan_animation_fps), FAN_BLADES.size()) if switched_on else 0
				blade = FAN_BLADES[frame]
			if blade != null:
				draw_texture_rect(blade, rect, false)
			draw_texture_rect(fan_front_override if fan_front_override != null else FAN_FRONT, rect, false)
			if not fan_facing_left:
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			if switched_on:
				# Low-contrast stepped airflow hints stay to the left of the fan.
				var direction := -1.0 if fan_facing_left else 1.0
				for i in range(3):
					var drift := fmod(_clock * 30.0 + i * 19.0, 36.0)
					var x := direction * (24.0 + drift)
					draw_rect(Rect2(Vector2(x, -19 + i * 9).round(), Vector2(8, 2)), Color(0.59, 0.86, 0.89, 0.24))
		Device.AC:
			# 空调本体挂在墙上，交互开关仍在地面玩家伸手可及的位置。
			# Wall-mount the AC while keeping its control accessible to floor-level players.
			# 用独立大轮廓避免误看成桌旁插座。
			# Use a distinct silhouette so it does not resemble a wall socket.
			# Original Art Team AC is 232:70, not a nearly square block.
			draw_texture_rect(TEAM_AC, AC_RENDER_RECT, false)
			draw_rect(Rect2(36, -138, 5, 5), Color("6be4db") if switched_on else Color("c28e67"))
			# 墙壁开关与作用范围独立标记，玩家走近时才显示互动键。
			# Keep the switch and area indicator separate; show interaction keys only nearby.
			draw_rect(Rect2(-12, -19, 24, 21), Color("63737d"))
			draw_rect(Rect2(-9, -16, 18, 15), Color("283c4a"))
			draw_rect(Rect2(3, -13, 4, 4), Color("82e4ed") if switched_on else Color("b36b63"))
			if switched_on:
				# 细冷气像素粒子，提示开关已生效，不盖住整个地图。
				# Subtle cold-air pixels show AC status without covering the scene.
				for i in 7:
					var drift := fmod(_clock * 27.0 + float(i * 23), 76.0)
					var x := -35.0 + float(i * 11) + sin(_clock * 1.5 + i) * 4.0
					draw_rect(Rect2(Vector2(x, -102 + drift).round(), Vector2(3, 5)), Color(0.56, 0.88, 0.97, 0.34))
				# 将范围提示压在地板边缘，不再让半圆弧横穿桌面、遮挡角色。
				# Move range markers to the floor instead of covering the desk with an arc.
				for i in range(-6, 7):
					var offset := float(i) * 18.0
					if absf(offset) <= effect_radius:
						draw_rect(Rect2(offset - 5.0, 21.0, 10.0, 2.0), Color(0.50, 0.87, 1.0, 0.29))
		Device.COMPUTER:
			draw_texture_rect(TEAM_MONITOR, MONITOR_RENDER_RECT, false)
			if charred:
				draw_rect(Rect2(-20, -31, 39, 25), Color("302d32", 0.92))
			elif switched_on:
				draw_rect(Rect2(-18, -30, 36, 22), Color("3b778e", 0.45))
			if charred:
				for i in range(4):
					draw_rect(Rect2(-16+i*9, -24-(i%2)*5, 3, 3), Color("463c43"))
			elif switched_on:
				draw_rect(Rect2(-15, -27, 28, 3), Color("87dad1"))
	# Colored notch signals interactivity without an extra giant HUD.
	draw_rect(Rect2(-4, 24, 8, 3), gold)
	if burned_to_ash:
		var ash_rect := Rect2(hit_offset - hit_size * 0.5, hit_size)
		draw_rect(ash_rect, Color("39383b", 0.94))
		draw_rect(Rect2(ash_rect.position.x, ash_rect.end.y - 5, ash_rect.size.x, 5), Color("77706a"))
	if burning:
		draw_rect(Rect2(-18, -40, 36, 5), Color("ec683b", 0.72))
	draw_condition_bar(Vector2(-16, -49))
	draw_burn_sprite()
