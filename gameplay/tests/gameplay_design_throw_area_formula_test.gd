## Throw damage uses the visible item box area divided by 70.
extends SceneTree
var failures: Array[String] = []
var passes := 0
func _initialize() -> void:
    call_deferred("_run")
func frames(n: int) -> void:
    for _i in n: await physics_frame
func check(ok: bool, message: String) -> void:
    print(("PASS: " if ok else "FAIL: ") + message)
    if ok: passes += 1
    else: failures.append(message)
func _run() -> void:
    var stage := (load("res://gameplay/garden/garden_level.tscn") as PackedScene).instantiate() as Node2D
    root.add_child(stage)
    await frames(7)
    var gm := stage.get_node("GardenMechanics")
    var p2 := stage.get_node("Player2") as GameplayPlayer
    var sizes: Dictionary = {
        GameplayGardenThrowable.Kind.APPLE: 400.0,
        GameplayGardenThrowable.Kind.GNOME: 400.0,
        GameplayGardenThrowable.Kind.MUSHROOM: 3220.0,
        GameplayGardenThrowable.Kind.HOSE_END: 800.0
    }
    for kind in sizes:
        var item: GameplayGardenThrowable = gm._make_throwable(kind, Vector2(300, 415), "Size%d" % int(kind))
        check(is_equal_approx(item._throw_pixel_area(), sizes[kind]),
            "Garden item %d uses measured Piskel art or 20x20 '?' pixels" % int(kind))
    var blue: GameplayGardenThrowable = gm._make_throwable(GameplayGardenThrowable.Kind.MUSHROOM,
        Vector2(330, 415), "BlueSize", 1)
    check(is_equal_approx(blue._throw_pixel_area(), 3100.0),
        "Blue mushroom measures its own visible Piskel crop (25x31 @2x)")
    p2.health_component.reset()
    var apple: GameplayGardenThrowable = gm._make_throwable(GameplayGardenThrowable.Kind.APPLE,
        Vector2(380, 415), "SmallApple")
    p2.global_position = Vector2(800, 445)
    p2.velocity = Vector2.ZERO
    apple.global_position = Vector2(745, 410)
    apple.thrower_index = 1
    apple.flying = true
    apple.flight_velocity = Vector2(300, 0)
    apple._physics_process(0.17)
    check(apple._impact_spent and p2.health_component.hp == p2.health_component.max_hp - 5
        and is_equal_approx(float(p2.health_component.get_meta("design_throw_fraction", 0.0)), 5.0 / 7.0),
        "A 20x20 apple hits the upper edge of the player box and applies 400/70 HP")
    check(p2.velocity == Vector2(90, -45) and apple.flight_velocity == Vector2(-75, -65),
        "Player and throwable recoil in opposite directions")
    p2.health_component.reset()
    apple.global_position = Vector2(745, 410)
    apple.flight_velocity = Vector2(300, 0)
    apple._physics_process(0.17)
    check(p2.health_component.hp == p2.health_component.max_hp,
        "The same throw cannot damage the player again even after invulnerability clears")
    p2.health_component.reset()
    check(is_zero_approx(float(p2.health_component.get_meta("design_throw_fraction",0.0))),
        "New health life clears sub-HP pending damage")

    # Use an oversized QA box to verify lethal impacts.
    var big: GameplayGardenThrowable = gm._make_throwable(GameplayGardenThrowable.Kind.GNOME,
        Vector2(745, 435), "Big400")
    big.design_art_size_override = Vector2(400,400)
    p2.global_position = Vector2(800,445)
    p2.velocity = Vector2.ZERO
    await frames(2)
    big.thrower_index = 1
    big.flying = true
    big.flight_velocity = Vector2(300,0)
    big._physics_process(0.17)
    check(big._impact_spent and p2.health_component.hp == 0,
        "A 400x400 throw can KO the player")
    p2.health_component.reset()
    p2.health_component.take_damage(1)
    var remainder_before := float(p2.health_component.get_meta("design_throw_fraction",0.0))
    var ignored: GameplayGardenThrowable = gm._make_throwable(GameplayGardenThrowable.Kind.APPLE,
        Vector2(350,420),"IframeIgnored")
    ignored._apply_throw_damage_to_player(p2)
    check(is_equal_approx(float(p2.health_component.get_meta("design_throw_fraction",0.0)),
        remainder_before), "A hit rejected during Eva invulnerability cannot bank damage")
    stage.queue_free()
    await frames(2)

    var room := (load("res://gameplay/msd/gameplay_msd.tscn") as PackedScene).instantiate()
    root.add_child(room)
    await frames(2)
    var book := room.get_node("Books/FloorBooks") as GameplayBurnableProp
    var thrower := room.get_node("Player1") as GameplayPlayer
    var opponent := room.get_node("Player2") as GameplayPlayer
    thrower.global_position = Vector2(90, 420)
    opponent.global_position = Vector2(175, 420)
    thrower.velocity = Vector2.ZERO
    thrower.facing = 1
    book.carried_by = thrower
    check(book.throw_from(thrower), "A carried book launches through its normal throw entry point")
    book._physics_process(0.2)
    check(opponent.health_component.hp == opponent.health_component.max_hp - 15
        and thrower.health_component.hp == thrower.health_component.max_hp,
        "A Living Room book hits the opponent for 15 HP and skips the thrower")
    opponent.health_component.reset()
    book.carried_by = thrower
    check(book.throw_from(thrower), "The same book can be thrown again")
    book._physics_process(0.2)
    check(opponent.health_component.hp == opponent.health_component.max_hp - 15,
        "A new throw can damage the same opponent")
    room.queue_free()
    await frames(2)
    print("DESIGN_THROW_AREA_FORMULA_SUMMARY failures=",failures.size()," passes=",passes)
    quit(0 if failures.is_empty() else 2)
