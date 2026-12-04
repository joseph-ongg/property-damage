## Audio for the default two-map playtest. Each arena owns its gameplay state.
extends Node

const GARDEN_MUSIC := preload("res://gameplay/audio/garden.mp3")
const ROOM_MUSIC := preload("res://gameplay/audio/living_room.mp3")
const FIRE_LOOP := preload("res://gameplay/audio/fire_burning.wav")
const FIRE_SHOOT := preload("res://gameplay/audio/fire_shoot.wav")
const LAND := preload("res://gameplay/audio/landing.wav")
const OBJECT_DESTROYED := preload("res://gameplay/audio/object_destroyed.wav")
const DEATH := preload("res://gameplay/audio/death.wav")
const GAME_START := preload("res://gameplay/audio/game_start.mp3")
const ROUND_END := preload("res://gameplay/audio/round_end.wav")
const GAME_OVER := preload("res://gameplay/audio/game_over.mp3")
const HERO_JUMPS: Array[AudioStream] = [
    preload("res://gameplay/audio/hero_jump_1.wav"),
    preload("res://gameplay/audio/hero_jump_2.wav"),
    preload("res://gameplay/audio/hero_jump_3.wav"),
]
const WOLF_VOICES: Array[AudioStream] = [
    preload("res://gameplay/audio/wolf_1.wav"),
    preload("res://gameplay/audio/wolf_2.wav"),
    preload("res://gameplay/audio/wolf_3.wav"),
    preload("res://gameplay/audio/wolf_4.wav"),
    preload("res://gameplay/audio/wolf_5.wav"),
    preload("res://gameplay/audio/wolf_6.wav"),
    preload("res://gameplay/audio/wolf_7.wav"),
    preload("res://gameplay/audio/wolf_8.wav"),
    preload("res://gameplay/audio/wolf_9.wav"),
    preload("res://gameplay/audio/wolf_10.wav"),
]

var _music: AudioStreamPlayer
var _fire: AudioStreamPlayer
var _effects: AudioStreamPlaybackPolyphonic
var _effects_player: AudioStreamPlayer
var _fire_visuals: Node
var _round_active := false


func _ready() -> void:
    _music = _make_player("ArenaMusic", -18.0)
    _fire = _make_player("FireAmbience", -22.0)
    _fire.stream = FIRE_LOOP
    _effects_player = _make_player("Effects", 0.0)
    var effects_stream := AudioStreamPolyphonic.new()
    effects_stream.polyphony = 16
    _effects_player.stream = effects_stream


func _make_player(player_name: String, level: float) -> AudioStreamPlayer:
    var player := AudioStreamPlayer.new()
    player.name = player_name
    player.volume_db = level
    add_child(player)
    return player


func start_round(arena: Node2D, garden: bool) -> void:
    _round_active = true
    _music.stream = GARDEN_MUSIC if garden else ROOM_MUSIC
    _music.play()
    _fire_visuals = arena.get_node("FireVisuals")
    _fire_visuals.fire_activity_changed.connect(_on_fire_activity)
    _on_fire_activity(_fire_visuals.has_active_fire())
    for player_name in ["Player1", "Player2"]:
        var player := arena.get_node(player_name) as GameplayPlayer
        player.motor.jumped.connect(_on_jump.bind(player))
        player.landed.connect(_on_landed)
        player.sparked.connect(_on_spark)
        player.magic_attacked.connect(_on_attack)
        if player.character_kind == "werewolf":
            player.health_component.damaged.connect(_on_wolf_hurt.bind(player))
    if garden:
        for fence: GameplayGardenFenceSegment in arena.get_node("Fences").get_children():
            fence.destroyed.connect(_on_fence_destroyed)
    else:
        var furniture := arena.get_node("MaterialGrid/FurnitureFireLayer") as GameplayFurnitureFireLayer
        furniture.object_destroyed.connect(_on_furniture_destroyed)
        for item: Node in get_tree().get_nodes_in_group("interactable_items"):
            if arena.is_ancestor_of(item):
                (item as GameplayInteractableItem).destroyed.connect(_on_item_destroyed)
    _play(GAME_START, -8.0)


func end_round() -> void:
    _round_active = false
    _music.stop()
    _fire.stop()
    _play(DEATH, -7.0)


## Played when the round result appears, after the death delay.
func play_round_end() -> void:
    _play(ROUND_END, -9.0)


func clear_round() -> void:
    _round_active = false
    if is_instance_valid(_fire_visuals):
        _fire_visuals.fire_activity_changed.disconnect(_on_fire_activity)
    _fire_visuals = null
    _music.stop()
    _fire.stop()
    _effects_player.stop()
    _effects = null


func finish_playtest() -> void:
    _play(GAME_OVER, -8.0)


func _play(stream: AudioStream, level: float) -> void:
    if _effects == null:
        _effects_player.play()
        _effects = _effects_player.get_stream_playback() as AudioStreamPlaybackPolyphonic
    if _effects != null:
        _effects.play_stream(stream, 0.0, level)


func _on_fire_activity(active: bool) -> void:
    if active and _round_active:
        if not _fire.playing:
            _fire.play()
    else:
        _fire.stop()


func _on_jump(player: GameplayPlayer) -> void:
    if _round_active:
        var voices := WOLF_VOICES if player.character_kind == "werewolf" else HERO_JUMPS
        _play(voices.pick_random(), -13.0)


func _on_landed() -> void:
    if _round_active:
        _play(LAND, -14.0)


func _on_spark(_index: int, _target: Vector2, _accepted: bool) -> void:
    if _round_active:
        _play(FIRE_SHOOT, -11.0)


func _on_attack(_index: int, player: GameplayPlayer) -> void:
    if not _round_active:
        return
    match player.character_kind:
        "mage": _play(FIRE_SHOOT, -11.0)
        "werewolf": _play(WOLF_VOICES.pick_random(), -12.0)


func _on_wolf_hurt(_amount: int, player: GameplayPlayer) -> void:
    if _round_active and player.health_component.is_alive():
        _play(WOLF_VOICES.pick_random(), -14.0)


func _on_item_destroyed(_source: int) -> void:
    if _round_active:
        _play(OBJECT_DESTROYED, -10.0)


func _on_furniture_destroyed(_id: String) -> void:
    _on_item_destroyed(-1)


func _on_fence_destroyed(_segment: int, source: int) -> void:
    _on_item_destroyed(source)
