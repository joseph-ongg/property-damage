extends SceneTree

var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if ok:
		print("PASS: ", label)
	else:
		failures.append(label)
		push_error("FAIL: " + label)


func _run() -> void:
	var scene: PackedScene = load("res://gameplay/msd/gameplay_msd.tscn")
	var room: Node2D = scene.instantiate()
	root.add_child(room)
	await physics_frame

	var fridge: GameplayAppliance = room.get_node("Appliances/FridgeDevice")
	var grid: MaterialGrid = room.get_node("MaterialGrid")
	var furniture: GameplayFurnitureFireLayer = room.get_node("MaterialGrid/FurnitureFireLayer")
	var food: GameplayWorldItem = room.get_node("WorldItems/Food")
	var food_cell := grid.world_to_cell(food.global_position)
	check(not fridge.switched_on and not food.removed_from_fridge,
		"scene starts with food stored in the closed fridge")
	check(furniture.furniture_at_cell(food_cell) == "FRIDGE"
		and grid.get_cell_material(food_cell.x, food_cell.y) == MaterialGrid.Materials.WOOD,
		"food overlaps fridge-owned grid fuel rather than owning separate fuel cells")

	var hp_before := food.hp
	food.ignite()
	check(not food.burning, "direct ignite cannot light food in the closed fridge")
	grid.ignite(food_cell.x, food_cell.y)
	check(grid.is_burning(food_cell.x, food_cell.y), "the real fridge grid cell accepts ignition")
	food._process(9.0)
	check(not food.burning and food.hp == hp_before,
		"persistent grid fire cannot ignite or damage food stored in the closed fridge")

	fridge.switched_on = true
	food._process(0.01)
	check(food.burning, "opening the fridge restores fire-contact ignition")
	fridge.switched_on = false
	food._process(0.1)
	check(food.burning, "closing the fridge does not automatically extinguish already-burning food")
	for _i in 3:
		fridge.switched_on = true
		check(not food.fire_ignition_blocked(), "open state is restored after repeated toggles")
		fridge.switched_on = false
		check(food.fire_ignition_blocked(), "closed state is restored after repeated toggles")

	var outside_food: GameplayWorldItem = room.get_node("WorldItems/Food2")
	outside_food.removed_from_fridge = true
	outside_food.global_position = Vector2(850, 478)
	var outside_cell := grid.world_to_cell(outside_food.global_position)
	grid.ignite(outside_cell.x, outside_cell.y)
	check(grid.is_burning(outside_cell.x, outside_cell.y), "the outside floor cell accepts ignition")
	outside_food._process(0.01)
	check(outside_food.burning,
		"food marked as removed from the fridge still ignites beside the closed fridge")
	outside_food.take_damage(outside_food.hp)
	check(outside_food.destroyed_item,
		"destroying outside food does not leave a live protected item")

	var carried_food: GameplayWorldItem = room.get_node("WorldItems/Food3")
	var player: GameplayPlayer = room.get_node("Player1")
	fridge.switched_on = true
	player.global_position = carried_food.global_position
	check(carried_food.pick_up(player) and carried_food.removed_from_fridge,
		"picking up food records that it has left the fridge")
	fridge.switched_on = false
	carried_food.ignite()
	check(carried_food.burning,
		"carried food is not protected by a closed fridge")
	check(carried_food.throw_from(player), "carried food can still be thrown")
	carried_food.burning = false
	carried_food.ignite()
	check(carried_food.burning,
		"thrown food remains unprotected by the closed fridge")

	room.queue_free()
	await physics_frame
	var reset_room: Node2D = scene.instantiate()
	root.add_child(reset_room)
	await physics_frame
	var reset_food: GameplayWorldItem = reset_room.get_node("WorldItems/Food")
	reset_food.ignite()
	check(not reset_food.burning,
		"round recreation restores initial fridge protection without stale state")
	reset_room.queue_free()

	print("FRIDGE_FOOD_FIRE_SUMMARY failures=", failures.size())
	quit(0 if failures.is_empty() else 1)
