extends SceneTree

var failures: Array[String] = []
var observed_cell := Vector2i(-1, -1)
var observed_cell_changes := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if ok:
		print("PASS: ", label)
	else:
		failures.append(label)
		push_error("FAIL: " + label)


func frames(count: int) -> void:
	for _i in count:
		await physics_frame


func start_playtest() -> Node2D:
	var app := (load("res://gameplay/integration/two_map_playtest/two_map_playtest.tscn") as PackedScene).instantiate() as Node2D
	root.add_child(app)
	await frames(3)
	app.call("_on_map_selected", "res://gameplay/playtest_main.tscn")
	await frames(4)
	return app


func make_test_platform(room: Node2D) -> StaticBody2D:
	var platform := StaticBody2D.new()
	platform.name = "ItemFuelTestPlatform"
	platform.position = Vector2(640, 300)
	platform.collision_layer = 1
	platform.collision_mask = 0
	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(160, 12)
	shape.shape = rectangle
	platform.add_child(shape)
	room.add_child(platform)
	return platform


func throw_and_land(book: GameplayBurnableProp, player: GameplayPlayer, destination: Vector2) -> bool:
	if book.carried_by != player:
		player.global_position = book.global_position
		player.velocity = Vector2.ZERO
		if not book.pick_up(player):
			return false
	player.global_position = destination
	player.velocity = Vector2.ZERO
	book.throw_speed = 0.0
	book.throw_lift = 0.0
	if not book.throw_from(player):
		return false
	for _i in 90:
		if not book.flying:
			return book.provides_grid_fuel()
		await physics_frame
	return false


func owned_cells(room: Node, book: GameplayBurnableProp) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var by_item: Dictionary = room.get("_book_fuel_cells_by_item")
	var cells: Array = by_item.get(book.get_instance_id(), [])
	for cell: Vector2i in cells:
		result.append(cell)
	return result


func _on_cell_changed(x: int, y: int) -> void:
	if Vector2i(x, y) == observed_cell:
		observed_cell_changes += 1


func _run() -> void:
	var app := await start_playtest()
	var room := app.get("arena") as Node2D
	var grid := room.get_node("MaterialGrid") as MaterialGrid
	var furniture := room.get_node("MaterialGrid/FurnitureFireLayer") as GameplayFurnitureFireLayer
	var book := room.get_node("Books/FloorBooks") as GameplayBurnableProp
	var second_book := room.get_node("Books/TableBooks") as GameplayBurnableProp
	var player := room.get_node("Player1") as GameplayPlayer
	player.set_physics_process(false)
	var test_platform := make_test_platform(room)
	await frames(2)
	var protected_stone := Vector2i(41, 17)
	grid.set_cell_material(protected_stone.x, protected_stone.y, MaterialGrid.Materials.STONE)

	check(absf(second_book.global_position.y - 392.0) < 2.0,
		"initial table book finishes its existing support correction")
	check(grid.get_cell_material(28, 26) == MaterialGrid.Materials.AIR
		and grid.get_cell_material(29, 26) == MaterialGrid.Materials.AIR
		and grid.get_cell_material(30, 26) == MaterialGrid.Materials.AIR,
		"initial support correction does not leave book-only fuel below the table")
	check(grid.get_cell_material(29, 25) == MaterialGrid.Materials.WOOD
		and furniture.furniture_at_cell(Vector2i(29, 25)) == "TABLE",
		"table material remains furniture-owned and is not claimed by its book")
	check(grid.get_cell_material(20, 30) == MaterialGrid.Materials.WOOD,
		"map floor material remains unchanged")

	check(await throw_and_land(book, player, Vector2(640, 252)),
		"book can be thrown and lands on the empty test platform")
	var initial_owned := owned_cells(room, book)
	check(not initial_owned.is_empty(), "a resting book registers fuel in previously empty cells")
	var first_cell := initial_owned[0]
	check(grid.get_cell_material(first_cell.x, first_cell.y) == MaterialGrid.Materials.WOOD,
		"resting book fuel is WOOD")
	check(grid.get_cell_material(protected_stone.x, protected_stone.y) == MaterialGrid.Materials.STONE
		and not owned_cells(room, book).has(protected_stone),
		"book fuel does not claim or replace pre-existing STONE material")
	var steady_version := int(grid.call("cell_material_write_version", first_cell.x, first_cell.y))
	await frames(5)
	check(int(grid.call("cell_material_write_version", first_cell.x, first_cell.y)) == steady_version,
		"stationary book does not rewrite material every frame")
	test_platform.collision_layer = 0
	await frames(2)
	check(book.flying and owned_cells(room, book).is_empty()
		and grid.get_cell_material(first_cell.x, first_cell.y) == MaterialGrid.Materials.AIR,
		"losing its supporting platform releases the book's fuel")
	test_platform.collision_layer = 1
	for _i in 90:
		if not book.flying:
			break
		await physics_frame
	check(book.provides_grid_fuel() and not owned_cells(room, book).is_empty(),
		"book falling after support loss registers again when it re-lands")

	player.global_position = book.global_position
	check(book.pick_up(player), "picking up a resting book succeeds")
	check(owned_cells(room, book).is_empty()
		and grid.get_cell_material(first_cell.x, first_cell.y) == MaterialGrid.Materials.AIR,
		"pickup releases the book's unique unburned fuel")
	check(book.throw_from(player), "the carried book starts flying")
	check(owned_cells(room, book).is_empty(),
		"flight does not register book fuel before landing")
	await frames(1)
	check(owned_cells(room, book).is_empty(),
		"book remains unregistered while it is in flight")
	for _i in 90:
		if not book.flying:
			break
		await physics_frame
	check(book.provides_grid_fuel() and not owned_cells(room, book).is_empty(),
		"book registers fuel again only after it lands")

	check(await throw_and_land(second_book, player, Vector2(640, 252)),
		"second book lands on the first book's fuel cells")
	var shared_cell := owned_cells(room, book)[0]
	var cell_records: Dictionary = room.get("_book_fuel_cells")
	var shared_record: Dictionary = cell_records[shared_cell]
	var shared_owners: Dictionary = shared_record["owners"]
	check(shared_owners.size() == 2,
		"overlapping books both own the shared fuel even though only one material write was needed")
	player.global_position = book.global_position
	check(book.pick_up(player), "first overlapping book can be picked up")
	cell_records = room.get("_book_fuel_cells")
	shared_record = cell_records[shared_cell]
	shared_owners = shared_record["owners"]
	check(shared_owners.size() == 1
		and grid.get_cell_material(shared_cell.x, shared_cell.y) == MaterialGrid.Materials.WOOD,
		"releasing one book preserves fuel still owned by the other")
	player.global_position = second_book.global_position
	check(second_book.pick_up(player), "last overlapping book can be picked up")
	check(grid.get_cell_material(shared_cell.x, shared_cell.y) == MaterialGrid.Materials.AIR,
		"last owner release restores the original AIR material")
	check(grid.get_cell_material(29, 25) == MaterialGrid.Materials.WOOD
		and furniture.furniture_at_cell(Vector2i(29, 25)) == "TABLE",
		"moving both books never clears table-owned fuel")

	check(await throw_and_land(book, player, Vector2(640, 252)),
		"book can be placed again for same-material write test")
	var external_cell := owned_cells(room, book)[0]
	var version_before_external_write := int(grid.call(
		"cell_material_write_version", external_cell.x, external_cell.y))
	observed_cell = external_cell
	observed_cell_changes = 0
	grid.cell_changed.connect(_on_cell_changed)
	grid.set_cell_material(external_cell.x, external_cell.y, MaterialGrid.Materials.WOOD)
	grid.cell_changed.disconnect(_on_cell_changed)
	check(int(grid.call("cell_material_write_version", external_cell.x, external_cell.y))
		== version_before_external_write + 1,
		"same-material writes advance the material version")
	check(observed_cell_changes == 0,
		"same-material writes preserve the existing cell_changed signal behavior")
	player.global_position = book.global_position
	check(book.pick_up(player), "book releases after an external same-material write")
	check(grid.get_cell_material(external_cell.x, external_cell.y) == MaterialGrid.Materials.WOOD,
		"version mismatch prevents clearing externally rewritten WOOD")

	check(await throw_and_land(book, player, Vector2(640, 252)),
		"book can be placed for burning-cell cleanup test")
	var burning_cell := owned_cells(room, book)[0]
	var version_before_ignition := int(grid.call(
		"cell_material_write_version", burning_cell.x, burning_cell.y))
	grid.ignite(burning_cell.x, burning_cell.y)
	check(int(grid.call("cell_material_write_version", burning_cell.x, burning_cell.y))
		== version_before_ignition,
		"ignition does not advance the material write version")
	grid.call("_update_burn_timers")
	check(int(grid.call("cell_material_write_version", burning_cell.x, burning_cell.y))
		== version_before_ignition,
		"burn-timer updates do not advance the material write version")
	var burning_timer := float(grid.call("cell_burn_timer", burning_cell.x, burning_cell.y))
	check(burning_timer > 0.0, "test cell has an active burn timer")
	player.global_position = book.global_position
	check(book.pick_up(player), "book can leave a burning fuel cell")
	check(grid.is_burning(burning_cell.x, burning_cell.y)
		and is_equal_approx(float(grid.call("cell_burn_timer", burning_cell.x, burning_cell.y)), burning_timer),
		"release preserves the existing fire and burn timer")
	cell_records = room.get("_book_fuel_cells")
	check(bool(cell_records[burning_cell]["pending_cleanup"]),
		"burning fuel keeps a pending cleanup record")
	grid.extinguish(burning_cell.x, burning_cell.y)
	await frames(2)
	check(grid.get_cell_material(burning_cell.x, burning_cell.y) == MaterialGrid.Materials.AIR
		and not room.get("_book_fuel_cells").has(burning_cell),
		"pending cleanup restores fuel after the cell is safe")

	check(await throw_and_land(book, player, Vector2(640, 252)),
		"book can be placed for ash preservation test")
	var ash_cell := owned_cells(room, book)[0]
	var original_wood_burn_time := grid.wood_burn_time
	grid.wood_burn_time = grid.tick_rate
	var version_before_burning_to_ash := int(grid.call(
		"cell_material_write_version", ash_cell.x, ash_cell.y))
	grid.ignite(ash_cell.x, ash_cell.y)
	grid.call("_update_burn_timers")
	grid.wood_burn_time = original_wood_burn_time
	check(grid.get_cell_material(ash_cell.x, ash_cell.y) == MaterialGrid.Materials.ASH
		and int(grid.call("cell_material_write_version", ash_cell.x, ash_cell.y))
			== version_before_burning_to_ash + 1,
		"burning to ASH records a material write")
	player.global_position = book.global_position
	check(book.pick_up(player), "book can leave a cell changed to ASH")
	check(grid.get_cell_material(ash_cell.x, ash_cell.y) == MaterialGrid.Materials.ASH,
		"cleanup never restores a pre-fire material over ASH")

	check(await throw_and_land(book, player, Vector2(640, 252)),
		"book can be placed for destruction cleanup test")
	var destroyed_cell := owned_cells(room, book)[0]
	check(book.take_damage(book.hp, 1), "ordinary item damage destroys the placed book")
	check(grid.get_cell_material(destroyed_cell.x, destroyed_cell.y) == MaterialGrid.Materials.AIR,
		"destroying a book releases its safe, uniquely owned fuel")

	check(await throw_and_land(second_book, player, Vector2(640, 252)),
		"second book can be placed for node-exit cleanup test")
	var exiting_cell := owned_cells(room, second_book)[0]
	second_book.queue_free()
	await frames(2)
	check(grid.get_cell_material(exiting_cell.x, exiting_cell.y) == MaterialGrid.Materials.AIR,
		"book node exit releases its safe fuel contribution")

	var old_room := room
	app.call("_start_round")
	await frames(5)
	var new_room := app.get("arena") as Node2D
	var new_grid := new_room.get_node("MaterialGrid") as MaterialGrid
	check(not is_instance_valid(old_room), "round reset frees the previous Living Room")
	check(new_grid.get_cell_material(28, 26) == MaterialGrid.Materials.AIR
		and new_grid.get_cell_material(29, 25) == MaterialGrid.Materials.WOOD,
		"round reset starts without the old seed residue and retains table fuel")

	app.queue_free()
	await frames(3)
	print("ITEM_FUEL_OWNERSHIP_SUMMARY failures=", failures.size())
	quit(0 if failures.is_empty() else 1)
