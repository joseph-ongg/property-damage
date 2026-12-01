extends SceneTree

const LIVING_ROOM_SCENE: PackedScene = preload("res://gameplay/msd/gameplay_msd.tscn")
const NATIVE_GRID_SCRIPT: Script = preload("res://onboarding/burn-box/material_grid.gd")

var failures: Array[String] = []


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


func _run() -> void:
	var room := LIVING_ROOM_SCENE.instantiate() as Node2D
	var grid_node := room.get_node("MaterialGrid") as Node2D
	grid_node.set_script(NATIVE_GRID_SCRIPT)
	root.add_child(room)
	await frames(5)

	var grid := grid_node as MaterialGrid
	var table_book := room.get_node("Books/TableBooks") as GameplayBurnableProp
	check(not grid.has_method("cell_material_write_version"),
		"native MaterialGrid does not expose the book-fuel version capability")
	check(bool(room.get("_book_fuel_support_checked"))
		and not bool(room.get("_book_fuel_enabled")),
		"book fuel support is checked once and disabled for this scene")
	check((room.get("_book_fuel_cells") as Dictionary).is_empty()
		and (room.get("_book_fuel_cells_by_item") as Dictionary).is_empty(),
		"unsupported grid registers no book-fuel contributions")
	check(grid.get_cell_material(28, 26) == MaterialGrid.Materials.AIR
		and grid.get_cell_material(29, 26) == MaterialGrid.Materials.AIR
		and grid.get_cell_material(30, 26) == MaterialGrid.Materials.AIR,
		"book-only cells remain untouched when capability is absent")

	room.call("_sync_book_fuel", table_book)
	room.call("_sync_book_fuel", table_book)
	check((room.get("_book_fuel_cells") as Dictionary).is_empty(),
		"repeated book sync stays disabled without version queries")

	var table_cell := Vector2i(29, 25)
	var table_material := grid.get_cell_material(table_cell.x, table_cell.y)
	var cleanup_records: Dictionary = room.get("_book_fuel_cells")
	cleanup_records[table_cell] = {
		"original_material": MaterialGrid.Materials.AIR,
		"write_version": 0,
		"owners": {},
		"pending_cleanup": true,
	}
	room.set("_book_fuel_cells", cleanup_records)
	room.call("_try_cleanup_book_fuel", table_cell)
	room.call("_process_pending_book_fuel_cleanup")
	check(grid.get_cell_material(table_cell.x, table_cell.y) == table_material
		and cleanup_records.has(table_cell),
		"unsupported grid skips cleanup and preserves existing furniture material")
	check(grid.get_cell_material(20, 30) == MaterialGrid.Materials.WOOD,
		"map material remains available to normal gameplay")

	room.queue_free()
	await frames(2)
	print("ITEM_FUEL_CAPABILITY_SUMMARY failures=", failures.size())
	quit(0 if failures.is_empty() else 1)
