## Both stages use the authored KO poses on a real Eva Health KO.
extends SceneTree

var failures: Array[String] = []
var passes := 0
func _initialize() -> void: call_deferred("_run")
func frames(n:int) -> void:
    for _i in n: await physics_frame
func check(ok:bool,msg:String) -> void:
    print(("PASS: " if ok else "FAIL: ")+msg)
    if ok: passes += 1
    else: failures.append(msg)

func _run() -> void:
    var paths := [
        "res://gameplay/garden/garden_level.tscn",
        "res://gameplay/playtest_main.tscn",
    ]
    var dead_textures := {
        "ninja": load("res://gameplay/art_team/exported/ninja_dead_0.png"),
        "werewolf": load("res://gameplay/art_team/exported/wolf_dead_0.png"),
    }
    var matchups: Array[Array] = [
        ["ninja", "werewolf", 1],
        ["werewolf", "ninja", 2],
        ["werewolf", "ninja", 1],
        ["ninja", "werewolf", 2],
    ]
    for path in paths:
        var map_tag := "Garden" if path.contains("garden") else "LivingRoom"
        for matchup in matchups:
            var loser_index: int = matchup[2]
            var selected: Array[String] = [matchup[0], matchup[1]]
            var loser_kind := selected[loser_index - 1]
            var shell := (load("res://gameplay/integration/two_map_playtest/two_map_playtest.tscn") as PackedScene).instantiate()
            shell.selected_kinds = selected
            root.add_child(shell)
            await frames(6)
            shell._on_map_selected(path)
            await frames(9)
            var loser := shell.arena.get_node("Player%d" % loser_index) as GameplayPlayer
            var winner := shell.arena.get_node("Player%d" % (3-loser_index)) as GameplayPlayer
            loser.health_component.invulnerable_time=0.0
            loser.health_component.take_damage(loser.health_component.max_hp,true)
            await frames(2)
            check(shell.round_over and shell.scores[3-loser_index]==1
                and shell.screen_mode=="fight",
                map_tag+"/P"+str(loser_index)+" real Eva Health KO ends only a round")
            check(loser.sprite.texture==dead_textures[loser_kind] and
                is_zero_approx(loser.sprite.rotation) and
                loser.get_node("NameTag").text=="KO",
                map_tag+"/P"+str(loser_index)+" displays the authored "+loser_kind+" KO pose")
            check(winner.sprite.texture not in dead_textures.values(),
                map_tag+" winner keeps an active pose")
            shell._start_round()
            await frames(12)
            var fresh := shell.arena.get_node("Player%d" % loser_index) as GameplayPlayer
            check(not shell.round_over and fresh.character_kind==loser_kind
                and fresh.sprite.texture not in dead_textures.values()
                and fresh.health_component.hp==fresh.health_component.max_hp,
                map_tag+" next round restores the fighter's active pose and full HP")
            shell.queue_free()
            await frames(3)
    print("LATEST_ART_MATCH_KO_SUMMARY failures=",failures.size()," passes=",passes)
    quit(0 if failures.is_empty() else 2)
