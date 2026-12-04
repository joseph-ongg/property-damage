## Actual keyboard controls for room items, distinct from direct-method QA.
extends SceneTree
var failures: Array[String] = []
func _initialize() -> void: call_deferred("_run")
func frames(n:int) -> void:
    for i in n: await physics_frame
func check(ok:bool,label:String) -> void:
    print(("PASS: " if ok else "FAIL: ") + label)
    if not ok: failures.append(label)
func key(code:Key,pressed:bool) -> void:
    var ev:=InputEventKey.new()
    ev.keycode=code
    ev.physical_keycode=code
    ev.pressed=pressed
    Input.parse_input_event(ev)
    Input.flush_buffered_events()
func tap(code:Key) -> void:
    key(code,true)
    await frames(2)
    key(code,false)
    await frames(2)
func _run() -> void:
    var room:= (load("res://gameplay/msd/gameplay_msd.tscn") as PackedScene).instantiate() as Node2D
    root.add_child(room)
    await frames(9)
    var p1:=room.get_node("Player1") as GameplayPlayer
    var p2:=room.get_node("Player2") as GameplayPlayer
    p2.global_position=Vector2(850,455)
    p2.velocity=Vector2.ZERO
    var plant := room.get_node("WorldItems/Plant") as GameplayWorldItem
    var sill := room.get_node("WindowSill") as GameplayOneWayLedge
    check(sill.world_surface_bounds().has_point(plant.global_position + Vector2(0, plant.support_half_height))
        and plant.provides_grid_fuel(), "Plant spawns supported on the upper-left windowsill")
    p1.global_position = Vector2(plant.global_position.x, 165)
    p1.velocity = Vector2.ZERO
    await frames(15)
    await tap(KEY_C)
    check(room.held_items.get(1) == plant, "Real P1 C key picks up plant from the sill")
    await tap(KEY_C)
    await frames(90)
    check(plant.destroyed_item and plant._shards_active, "Thrown plant breaks into shards on impact")
    p1.global_position=Vector2(324,455)
    p1.velocity=Vector2.ZERO
    await frames(6)
    await tap(KEY_C)
    var carried:=room.held_items.get(1) as GameplayBurnableProp
    check(is_instance_valid(carried) and carried.item_name=="PLUSHIE",
        "Real P1 C key picks up Plushie")
    await tap(KEY_C)
    check(not room.held_items.has(1), "Second real C key throws held object")
    p1.global_position=Vector2(648,455)
    p1.velocity=Vector2.ZERO
    await frames(6)
    var ac:=room.get_node("Appliances/ACDevice") as GameplayAppliance
    await tap(KEY_E)
    check(ac.switched_on, "Real E activates AC")
    await tap(KEY_E)
    check(not ac.switched_on, "Real E deactivates AC")
    p1.global_position=Vector2(780,478)
    p1.velocity=Vector2.ZERO
    await frames(6)
    var hints:=room.get_node("InteractionHints")
    var fridge:=room.get_node("Appliances/FridgeDevice") as GameplayAppliance
    var microwave:=room.get_node("WorldItems/Microwave") as GameplayWorldItem
    check("OPEN FRIDGE" in hints.hint_for(p1) and "MICROWAVE" not in hints.hint_for(p1),
        "The floor offers the fridge prompt")
    await tap(KEY_E)
    check(fridge.switched_on and not microwave.opened, "Real E opens the fridge from the floor")
    await tap(KEY_W)
    await frames(20)
    await tap(KEY_W)
    await frames(75)
    var landing:=p1.get_last_slide_collision()
    check(p1.is_on_floor() and landing != null and landing.get_collider() == room.get_node("FridgeTop"),
        "Double jump lands on the fridge top")
    check("OPEN MICROWAVE" in hints.hint_for(p1), "Fridge top offers the microwave prompt")
    await tap(KEY_E)
    check(microwave.opened, "Real E opens the microwave from the fridge top")
    key(KEY_S,true)
    await frames(2)
    await tap(KEY_E)
    check(not microwave.opened and not microwave.powered,
        "First real S+E closes microwave door before cooking")
    await tap(KEY_E)
    key(KEY_S,false)
    await frames(2)
    check(microwave.powered,"Second real S+E starts microwave cooking")
    # P2 has a distinct interaction input; both players must be able to act.
    p1.global_position=Vector2(230,455)
    p2.global_position=Vector2(648,455)
    p2.velocity=Vector2.ZERO
    await frames(5)
    await tap(KEY_SHIFT)
    check(ac.switched_on, "P2 physical Shift also interacts with AC")
    room.queue_free()
    await frames(2)
    print("LIVING_KEYBOARD_INTERACTION_SUMMARY failures=",failures.size())
    quit(0 if failures.is_empty() else 2)
