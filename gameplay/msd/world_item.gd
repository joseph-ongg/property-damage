## Configurable room object. New prop types can reuse the same tags and HP rules.
class_name GameplayWorldItem
extends GameplayBurnableProp

enum Kind { CLOCK, PAINTING, MICROWAVE, OUTLET, TRASHCAN, PLUSHIE, PLANT, BOOKSHELF, FOOD, CABLE }

const NUGGET: Texture2D = preload("res://gameplay/msd/art/nugget.png")
const CLOCK_ART: Texture2D = preload("res://gameplay/msd/art/clock_complete.png")
const PAINTING_ART: Texture2D = preload("res://gameplay/msd/art/framed_landscape.png")
const MICROWAVE_ART: Texture2D = preload("res://gameplay/msd/art/microwave.png")
const OPEN_MICROWAVE: Texture2D = preload("res://gameplay/msd/art/microwave_open.png")
const BURNT_MICROWAVE: Texture2D = preload("res://gameplay/msd/art/burnt/microwave.png")
const FAN_PLUG: Texture2D = preload("res://gameplay/msd/art/fan_plug.png")
const OUTLET: Texture2D = preload("res://gameplay/msd/art/outlet.png")
const OUTLET_PLUGGED: Texture2D = preload("res://gameplay/msd/art/outlet_plugged.png")
const TRASHCAN: Texture2D = preload("res://gameplay/msd/art/trashcan.png")
const PLUSH: Texture2D = preload("res://gameplay/msd/art/plush.png")
const PLANT: Texture2D = preload("res://gameplay/msd/art/plant.png")
const BROKEN_PLANT: Texture2D = preload("res://gameplay/msd/art/broken_plant.png")
const CABBAGE: Texture2D = preload("res://gameplay/msd/art/cabbage.png")
const MICROWAVE_RENDER_RECT := Rect2(-37, -17, 73, 40)
const OUTLET_PLUG_TIP := Vector2(7, 12)
const SHARD_DAMAGE := 5
const SHARD_STEP_HEIGHT := 14.0
const SHARD_CLEARANCE := 12.0
const SHARD_KNOCKBACK := Vector2(115.0, -115.0)

@export var kind: Kind = Kind.CLOCK
@export var food_heal: float = 20.0
@export var use_kind_defaults: bool = true

var opened: bool = false
var powered: bool = false
var plugged: bool = false:
	set(value):
		plugged = value
		queue_redraw()
var contents: int = 3
var cook_age: float = 0.0
var warm: bool = false
var _trash_cooldowns: Dictionary = {}
var _shards_active: bool = false
var _shard_contacts: Dictionary[int, bool] = {}
var _shard_fall_speed := 0.0
var removed_from_fridge: bool = false
var _prior_trash_feet: Dictionary = {}


func _ready() -> void:
	if use_kind_defaults:
		_apply_kind_defaults()
	width = hit_size.x
	super._ready()
	if kind == Kind.FOOD:
		(get_node("../../Appliances/FridgeDevice") as GameplayAppliance).state_changed.connect(func(_device: int, _state: bool, _player: int) -> void: queue_redraw())


func _apply_kind_defaults() -> void:
	match kind:
		Kind.CLOCK:
			item_name = "CLOCK"; max_hp = 5; hit_size = Vector2(44, 44); tags = ["flammable", "throwable", "fragile"]
		Kind.PAINTING:
			item_name = "PAINTING"; max_hp = 3; hit_size = Vector2(66, 48); tags = ["flammable", "throwable", "fragile"]
		Kind.MICROWAVE:
			item_name = "MICROWAVE"; max_hp = 8; hit_size = Vector2(62, 44); tags = ["flammable"]
		Kind.OUTLET:
			item_name = "OUTLET"; max_hp = INF; hit_size = Vector2(18, 22); tags = ["flammable"]
		Kind.TRASHCAN:
			item_name = "TRASHCAN"; max_hp = 5; hit_size = Vector2(38, 52); tags = ["flammable"]
		Kind.PLUSHIE:
			item_name = "PLUSHIE"; max_hp = 3; hit_size = Vector2(32, 30); tags = ["flammable", "throwable"]
		Kind.PLANT:
			item_name = "PLANT"; max_hp = 5; hit_size = Vector2(32, 48); tags = ["flammable", "throwable", "fragile"]
		Kind.BOOKSHELF:
			item_name = "BOOKSHELF"; max_hp = INF; hit_size = Vector2(184, 138); tags = ["flammable"]
		Kind.FOOD:
			item_name = "FOOD"; max_hp = 1; hit_size = Vector2(18, 14); tags = ["flammable", "throwable", "fragile"]
		Kind.CABLE:
			item_name = "FAN CABLE"; max_hp = 5; hit_size = Vector2(14, 14); tags = ["flammable", "throwable"]


func can_interact(player: GameplayPlayer) -> bool:
	if kind == Kind.FOOD and not removed_from_fridge and not (get_node("../../Appliances/FridgeDevice") as GameplayAppliance).switched_on:
		return false
	if kind == Kind.OUTLET and not plugged:
		return false
	return not destroyed_item and kind in [Kind.MICROWAVE, Kind.OUTLET, Kind.FOOD, Kind.BOOKSHELF] and interaction_point().distance_to(player.global_position) <= 72.0 and GameplayInteractionLOS.has_path(player, interaction_point())


func interaction_point() -> Vector2:
	return global_position


func can_pick_up(player: GameplayPlayer) -> bool:
	if kind == Kind.CABLE and plugged:
		return false
	if kind == Kind.FOOD and not removed_from_fridge and not (get_node("../../Appliances/FridgeDevice") as GameplayAppliance).switched_on:
		return false
	return super.can_pick_up(player)


func fire_ignition_blocked() -> bool:
	if kind != Kind.FOOD or removed_from_fridge:
		return false
	var fridge: GameplayAppliance = get_node("../../Appliances/FridgeDevice") as GameplayAppliance
	return not fridge.switched_on


func pick_up(player: GameplayPlayer) -> bool:
	if not super.pick_up(player):
		return false
	if kind == Kind.FOOD:
		removed_from_fridge = true
	return true


func action_for() -> String:
	match kind:
		Kind.MICROWAVE:
			if opened:
				return "TAKE NUGGET" if contents > 0 else "CLOSE MICROWAVE"
			return "OPEN MICROWAVE"
		Kind.OUTLET: return "UNPLUG FAN CABLE" if plugged else "OUTLET"
		Kind.FOOD: return "EAT FOOD"
		Kind.BOOKSHELF: return "CLIMB BOOKSHELF"
	return "INTERACT"


func interact(player: GameplayPlayer) -> bool:
	if not can_interact(player):
		return false
	match kind:
		Kind.MICROWAVE:
			if opened:
				if contents > 0:
					contents -= 1
					player.heal(50.0 if warm else 20.0)
				else:
					opened = false
			else:
				opened = true
				powered = false
		Kind.FOOD:
			player.heal(food_heal)
			take_damage(hp)
		Kind.BOOKSHELF:
			player.global_position = Vector2(global_position.x, global_position.y - hit_size.y * 0.5 - 34.0)
			player.velocity = Vector2.ZERO
	queue_redraw()
	return true


func _trap_player(player: GameplayPlayer) -> void:
	if _trash_cooldowns.has(player.player_index):
		return
	_trash_cooldowns[player.player_index] = true
	player.take_damage(25.0, false)
	player.set_physics_process(false)
	get_tree().create_timer(2.0).timeout.connect(func() -> void:
		if is_instance_valid(player):
			player.respawn(player.health <= 0.0)
			player.set_physics_process(true)
		_trash_cooldowns.erase(player.player_index), CONNECT_ONE_SHOT)


func toggle_microwave_power() -> void:
	if kind != Kind.MICROWAVE or destroyed_item:
		return
	if opened:
		opened = false
	elif contents > 0:
		powered = not powered
		if powered:
			cook_age = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	super._process(delta)
	if powered and kind == Kind.MICROWAVE and not destroyed_item:
		cook_age += delta
		if cook_age >= 10.0:
			warm = true
			powered = false
			queue_redraw()
	if kind == Kind.TRASHCAN:
		var rim_y := global_position.y - hit_size.y * 0.5
		for player: GameplayPlayer in [get_tree().get_first_node_in_group("player_1") as GameplayPlayer, get_tree().get_first_node_in_group("player_2") as GameplayPlayer]:
			if player == null:
				continue
			var feet_y := player.global_position.y + 18.0
			var previous: float = _prior_trash_feet.get(player.player_index, feet_y)
			_prior_trash_feet[player.player_index] = feet_y
			if player.velocity.y > 0.0 and previous <= rim_y and feet_y >= rim_y and absf(player.global_position.x - global_position.x) < hit_size.x * 0.35:
				_trap_player(player)
	if kind == Kind.CABLE:
		queue_redraw()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not _shards_active:
		return
	# Debris from a midair or wall impact falls onto the first surface below.
	_shard_fall_speed += drop_gravity * delta
	var travel := _shard_fall_speed * delta
	var ground := _world_ray(global_position,
		global_position + Vector2(0, support_half_height + travel + 1.0), false)
	if ground.is_empty():
		global_position.y += travel
		_shard_contacts.clear()
		return
	global_position.y = ground.position.y - support_half_height
	_shard_fall_speed = 0.0
	_check_shard_contacts(ground.position.y)


func _check_shard_contacts(surface_y: float) -> void:
	var half_width := BROKEN_PLANT.get_width() * 0.5
	var room := get_parent().get_parent()
	for index in [1, 2]:
		var player := room.get_node_or_null("Player%d" % index) as GameplayPlayer
		if player == null or not player.is_physics_processing():
			continue
		var feet := player.hazard._feet_world(player) + Vector2(0, player.hazard.feet_inset)
		var offset := Vector2(feet.x - global_position.x, feet.y - surface_y)
		if _shard_contacts.has(index):
			# The bounce can briefly move the feet outside the hit area. Rearm
			# only after leaving the wider contact area.
			if absf(offset.x) > half_width + SHARD_CLEARANCE or absf(offset.y) > SHARD_STEP_HEIGHT + SHARD_CLEARANCE:
				_shard_contacts.erase(index)
			continue
		if absf(offset.x) > half_width or offset.y < -SHARD_STEP_HEIGHT or offset.y > 4.0:
			continue
		if player.health_component.take_damage(SHARD_DAMAGE):
			_shard_contacts[index] = true
			if player.health_component.is_alive():
				var away := signf(offset.x) if not is_zero_approx(offset.x) else -float(player.facing)
				player.velocity.x = away * SHARD_KNOCKBACK.x
				player.velocity.y = minf(player.velocity.y, SHARD_KNOCKBACK.y)


func _break_from_throw() -> void:
	super._break_from_throw()
	if kind == Kind.PLANT:
		_shards_active = true
		queue_redraw()


func reset_plant_shards() -> void:
	_shards_active = false
	_shard_contacts.clear()
	_shard_fall_speed = 0.0


func _draw() -> void:
	if ash_visual_transferred:
		return
	if kind == Kind.FOOD and not removed_from_fridge and not (get_node("../../Appliances/FridgeDevice") as GameplayAppliance).switched_on:
		return
	if burned_to_ash:
		draw_rect(Rect2(-hit_size.x * 0.35, hit_size.y * 0.3, hit_size.x * 0.7, 6), Color("514b49"))
		draw_rect(Rect2(-hit_size.x * 0.25, hit_size.y * 0.3 - 4, hit_size.x * 0.5, 4), Color("77706a"))
		draw_burn_sprite()
		return
	var sprite_tint := Color("#777177") if destroyed_item else Color.WHITE
	var condition_bar_y := -hit_size.y * 0.5 - 11.0
	match kind:
		Kind.CLOCK:
			draw_texture_rect_region(CLOCK_ART, Rect2(-22, -22, 44, 44),
				Rect2(20, 20, 94, 96), sprite_tint)
		Kind.PAINTING:
			draw_texture(PAINTING_ART, -PAINTING_ART.get_size() * 0.5, sprite_tint)
		Kind.MICROWAVE:
			var burnt := burning or _burn_age > 0.0
			draw_texture_rect(BURNT_MICROWAVE if burnt else MICROWAVE_ART, MICROWAVE_RENDER_RECT, false, sprite_tint)
			if not burning and not destroyed_item:
				draw_rect(Rect2(19, -6, 5, 5), Color("e4a454") if powered else Color("b4c1b5"))
				if opened:
					draw_texture(OPEN_MICROWAVE, Vector2(-29, -9))
					for i in contents:
						draw_texture_rect(NUGGET, Rect2(-29 + i * 11, -3, 12, 12), false)
		Kind.OUTLET:
			draw_texture(OUTLET_PLUGGED if plugged else OUTLET, Vector2(-9, -13))
		Kind.TRASHCAN:
			draw_texture_rect(TRASHCAN, Rect2(-14, -26, 29, 52), false, sprite_tint)
		Kind.PLUSHIE:
			draw_texture_rect(PLUSH, Rect2(-15, -15, 30, 30), false, sprite_tint)
		Kind.PLANT:
			if _shards_active:
				var size := BROKEN_PLANT.get_size()
				draw_texture(BROKEN_PLANT, Vector2(-size.x * 0.5, support_half_height - size.y))
			else:
				draw_texture(PLANT, Vector2(-18, -support_half_height), sprite_tint)
			condition_bar_y = -support_half_height - 11.0
		Kind.BOOKSHELF:
			# Artwork already exists in the room texture; show condition through a bar.
			pass
		Kind.FOOD:
			draw_texture(CABBAGE, Vector2(-8, -8), sprite_tint)
		Kind.CABLE:
			var fan: GameplayAppliance = get_node("../../Appliances/FanDevice") as GameplayAppliance
			var cable_end := OUTLET_PLUG_TIP if plugged else Vector2(8, 6)
			draw_line(cable_end, fan.global_position - global_position, Color("333942"), 3.0)
			if not plugged:
				draw_texture(FAN_PLUG, Vector2(-10, -12), sprite_tint)
	draw_condition_bar(Vector2(-16, condition_bar_y))
	draw_burn_sprite()
