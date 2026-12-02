<<<<<<< HEAD
## Product F5 launcher regression: Title -> Lobby -> Arena.
=======
## F5 release launcher regression: show Angela's character and map selection
## before loading the same real two-player room.
>>>>>>> suwen/full-game-integration-20261114
extends SceneTree

var failures: Array[String] = []


func _initialize() -> void:
    call_deferred("_run")


func check(ok: bool, message: String) -> void:
    if ok:
        print("PASS: ", message)
    else:
        failures.append(message)
        push_error("FAIL: " + message)


func _run() -> void:
<<<<<<< HEAD
    var startup := str(ProjectSettings.get_setting("application/run/main_scene", ""))
<<<<<<< HEAD
    check(startup == "res://gameplay/presentation/main_menu.tscn",
        "F5 starts a dedicated pixel fantasy title screen")
    var scene := load(startup) as PackedScene
    check(scene != null, "title scene loads")
    if scene == null:
        quit(1)
        return
    var main := scene.instantiate()
    root.add_child(main)
    current_scene = main
    await physics_frame
    check(main.has_node("Background") and main.start_button != null,
        "title displays original pixel backdrop and LOCAL VERSUS")
    main.start_button.pressed.emit()
    await create_timer(0.12).timeout
    for i in 4:
        await physics_frame
    var fighter := current_scene
    check(fighter != null and fighter.name == "FighterSelect",
        "start enters new two-player character registration")
    if fighter != null and fighter.name == "FighterSelect":
        check(fighter.start_button.disabled and fighter.player_kinds.size() == 2,
            "both players must confirm their independent character choices")
        fighter.ready_buttons[0].button_pressed = true
        fighter.ready_buttons[1].button_pressed = true
        fighter._continue_to_maps()
        await create_timer(0.13).timeout
    for i in 3:
        await physics_frame
    var lobby := current_scene
    check(lobby != null and lobby.name == "MapSelect",
        "ready players reach Angela's original map selection")
    if lobby != null and lobby.name == "MapSelect":
        check(lobby.list.get_child_count() == 3,
            "Angela's original label and two map buttons are unchanged")
        check(lobby.has_node("LobbyDecor"),
            "the third arena button belongs to a separate UI layer")
        lobby._load_map("res://gameplay/playtest_main.tscn")
    for i in 8:
        await physics_frame
    var game := current_scene
    var arena := game.get_node_or_null("GameplayMSD") if game != null else null
    check(arena != null, "lobby leads to actual Living Room battle")
    if arena != null:
        var p1 := arena.get_node("Player1") as GameplayPlayer
        var p2 := arena.get_node("Player2") as GameplayPlayer
        check(p1 != null and p2 != null, "two fighters spawn")
        check(arena.get_node("MatchManager") is GameplayMatchManager,
            "match manages rounds and best-of-three result")
        check(arena.get_node("PauseOverlay") != null, "arena has shared pause")
    if game != null:
        game.queue_free()
=======
    check(startup == "res://gameplay/MapSelection/map_select.tscn",
        "F5 starts Angela's latest map and character selection menu")
    var scene := load(startup) as PackedScene
    check(scene != null, "project launcher loads")
    if scene == null:
        quit(1)
        return
    var menu := scene.instantiate()
    root.add_child(menu)
    current_scene = menu
    await physics_frame
    check(menu.player1_select != null and menu.player2_select != null,
        "F5 exposes both independent character selectors")
    menu._load_map("res://gameplay/playtest_main.tscn")
    for _i in 65:
        await physics_frame
    var instance := current_scene
    var arena := instance.get_node_or_null("GameplayMSD") if instance != null else null
    check(arena != null, "menu starts actual two-player Gameplay arena")
    if arena != null:
        var p1 := arena.get_node("Player1") as GameplayPlayer
        var p2 := arena.get_node("Player2") as GameplayPlayer
        check(p1 != null and p2 != null, "both player controllers exist")
        check(p1.is_on_floor() and p2.is_on_floor(), "players spawn on the arena floor")
        check(arena.get_node("FireBridge").grid() == arena.get_node("MaterialGrid"),
            "fire input is wired into Ethan's working MaterialGrid")
        check(arena.get_node("MatchManager") is GameplayMatchManager,
            "the arena has a best-of-three round manager")
        check(arena.has_node("WorldItems") and arena.has_node("Books"),
            "Austin's item interaction scene is active")
    if instance != null:
        instance.queue_free()
>>>>>>> suwen/full-game-integration-20261114
    print("PROJECT_START_SUMMARY failures=", failures.size())
    quit(0 if failures.is_empty() else 1)
=======
	var startup: String = str(ProjectSettings.get_setting("application/run/main_scene", ""))
	var integration_entry := startup == "res://gameplay/integration/two_map_playtest/two_map_playtest.tscn"
	check(startup == "res://gameplay/playtest_main.tscn" or integration_entry,
		"F5 starts the original playable room OR the isolated two-map playtest front door")
	var scene: PackedScene = load(startup)
	check(scene != null, "configured F5 launch scene loads")
	if scene == null:
		quit(1)
		return
	var instance: Node2D = scene.instantiate()
	root.add_child(instance)
	for _i in 65:
		await physics_frame
	if integration_entry:
		check(str(instance.get("screen_mode")) == "character",
			"experimental two-map F5 entry provides real character choices")
		instance.call("_on_map_selected", "res://gameplay/playtest_main.tscn")
		# The UI now precedes the game: let the newly loaded fighters settle
		# on the ground before applying the original grounded-spawn contract.
		for _i in 65:
			await physics_frame
	var arena: Node2D = (
		instance.get_node_or_null("ArenaHost/GameplayMSD") if integration_entry
		else instance.get_node_or_null("GameplayMSD"))
	check(arena != null, "F5 can launch the real two-player Living Room arena")
	if arena != null:
		var p1: GameplayPlayer = arena.get_node("Player1")
		var p2: GameplayPlayer = arena.get_node("Player2")
		check(p1 != null and p2 != null, "F5 scene has both independent player controllers")
		check(p1.is_on_floor() and p2.is_on_floor(), "both players spawn safely on the arena floor")
		var grid: MaterialGrid = arena.get_node("MaterialGrid")
		var bridge: GameplayFireBridge = arena.get_node("FireBridge")
		check(bridge.grid() == grid, "F5 scene connects Spark to the active test material grid")
		check(arena.get_node("HUD/Controls") != null and arena.get_node("HUD/ControlsP2") != null, "F5 scene shows both control guides")
	instance.queue_free()
	print("PROJECT_START_SUMMARY failures=", failures.size())
	quit(0 if failures.is_empty() else 1)
>>>>>>> main
