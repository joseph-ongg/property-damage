<<<<<<< HEAD
<<<<<<< HEAD
## Garden MVP with accurate integer pixel scaling, destructible original
## Piskel plant layers, and Art-pixel-derived flammable Simulation cells.
## Shares the actual Character/Health, item damage, projectile, grid, and
## best-of-three MatchManager with Living Room.
=======
## Playable Garden battle using Art Team's original Garden backdrop.
## Shares real Player, Health, Simulation fire, projectile and MatchManager code
## with the Living Room; uses a deliberately smaller set of Garden props.
>>>>>>> suwen/full-game-integration-20261114
extends Node2D

@export var experimental_books_enabled: bool = false
@export var experimental_appliances_enabled: bool = false

<<<<<<< HEAD
const FUEL_TEXTURE: Texture2D = preload("res://gameplay/garden/art_generated/garden_fuel_mask.png")
# Three Art Team flower, trunk and mushroom silhouettes split from the
# original background. Keep names for external tests/integration contract.
const ITEMS := [
    {"name":"Roses", "kind":"rose", "label":"ROSES", "position":Vector2(210, 243),
        "hit_size":Vector2(305, 358), "hp":10.0},
    {"name":"Tree", "kind":"tree", "label":"TREE",  "position":Vector2(731, 238),
        "hit_size":Vector2(360, 476), "hp":25.0},
    {"name":"Mushrooms", "kind":"mushrooms", "label":"MUSHROOMS", "position":Vector2(562, 441),
        "hit_size":Vector2(328, 60), "hp":7.0},
]

const MARKERS := {"rose": Color.RED, "tree": Color.GREEN, "mushrooms": Color.BLUE}
var _fuel_mask: Image
var _material_at_start: Dictionary = {}

=======
const ITEM_STEMS := [
    {"name": "ROSES", "position": Vector2(280, 302), "size": Vector2(92, 74), "hp": 5.0},
    {"name": "TREE", "position": Vector2(817, 300), "size": Vector2(78, 175), "hp": 20.0},
    {"name": "MUSHROOMS", "position": Vector2(760, 449), "size": Vector2(74, 45), "hp": 5.0},
]

>>>>>>> suwen/full-game-integration-20261114

func _ready() -> void:
    $Player1.magic_attacked.connect(_on_attack)
    $Player2.magic_attacked.connect(_on_attack)
<<<<<<< HEAD
    _fuel_mask = FUEL_TEXTURE.get_image()
    _seed_fuel()
    for spec in ITEMS:
        var item := GameplayGardenProp.new()
        item.name = str(spec["name"])
        item.item_name = str(spec["label"])
        item.motif = str(spec["kind"])
        item.position = spec["position"]
        item.hit_size = spec["hit_size"]
        item.max_hp = float(spec["hp"])
        item.tags = ["flammable", "fragile"]
        $GardenItems.add_child(item)
        item.destroyed.connect(_on_item_destroyed.bind(item))


func _seed_fuel() -> void:
    var grid: MaterialGrid = $MaterialGrid
    # Mask was computed from actual rose/tree/mushroom source pixels; air
    # and the stone fence are never repainted as giant flammable rectangles.
    for x in grid.width:
        for y in grid.height:
            var pigment := _fuel_mask.get_pixel(x, y)
            if pigment.r > 0.9 or pigment.g > 0.9 or pigment.b > 0.9:
                grid.set_cell_material(x, y, MaterialGrid.Materials.WOOD)


func _clear_prop_fuel(prop: GameplayGardenProp) -> void:
    var pigment: Color = MARKERS.get(prop.motif, Color.TRANSPARENT)
    var grid: MaterialGrid = $MaterialGrid
    for x in grid.width:
        for y in grid.height:
            var cell_color := _fuel_mask.get_pixel(x, y)
            if cell_color == pigment and grid.get_cell_material(x, y) == MaterialGrid.Materials.WOOD:
                grid.set_cell_material(x, y,
                    MaterialGrid.Materials.ASH if prop.burned_to_ash else MaterialGrid.Materials.AIR)
=======
    for spec in ITEM_STEMS:
        var item := GameplayInteractableItem.new()
        item.name = str(spec["name"]).capitalize()
        item.item_name = str(spec["name"])
        item.position = spec["position"]
        item.hit_size = spec["size"]
        item.max_hp = spec["hp"]
        item.tags = ["flammable", "fragile"]
        $GardenItems.add_child(item)
        item.destroyed.connect(_on_item_destroyed)
        _seed_fuel(item)
    var label := Label.new()
    label.position = Vector2(18, 40)
    label.text = "GARDEN  ·  P1: WASD / F / G  ·  P2: Arrows / Enter / Period"
    label.add_theme_color_override("font_color", Color("#f5e7c4"))
    $HUD.add_child(label)


func _seed_fuel(item: GameplayInteractableItem) -> void:
    var grid: MaterialGrid = $MaterialGrid
    var bounds := item.hit_rect()
    var first := grid.world_to_cell(bounds.position)
    var last := grid.world_to_cell(bounds.end - Vector2.ONE)
    for x in range(maxi(0, first.x), mini(grid.width, last.x + 1)):
        for y in range(maxi(0, first.y), mini(grid.height, last.y + 1)):
            grid.set_cell_material(x, y, MaterialGrid.Materials.WOOD)
>>>>>>> suwen/full-game-integration-20261114


func _on_attack(_player_index: int, player: GameplayPlayer) -> void:
    var projectile := GameplayMagicBolt.new()
    $Projectiles.add_child(projectile)
    projectile.initialize(player)


<<<<<<< HEAD
func _on_item_destroyed(player_index: int, prop: GameplayGardenProp) -> void:
    _clear_prop_fuel(prop)
    if player_index in [1, 2]:
        var player := get_node("Player%d" % player_index) as GameplayPlayer
        player.reward_destruction()
=======
func _on_item_destroyed(player_index: int) -> void:
    if player_index == 1 or player_index == 2:
        var attacker := get_node("Player%d" % player_index) as GameplayPlayer
        attacker.reward_destruction()
>>>>>>> suwen/full-game-integration-20261114
=======
## Design-owned Garden arena. Separate from Angela's map selector and the
## Living Room controller; no new third arena or global gameplay rewrite.
extends Node2D

## Small handoff to Angela's match controller; this scene does not own the
## final best-of-three loop, winner UI, or map navigation.
signal player_defeated(loser_index: int, winner_index: int)

var _legacy_health_last: Dictionary = {}
var _legacy_health_carry: Dictionary = {}
var _round_finished: bool = false
var _initial_player_positions: Dictionary = {}

@export var experimental_books_enabled: bool = false
@export var experimental_appliances_enabled: bool = false


func _ready() -> void:
    # Austin's optional item base discovers a fire bridge using this
    # group. The registration belongs to this Garden scene only.
    $FireBridge.add_to_group("room_fire_bridge")
    for player_index in [1, 2]:
        var player := get_node("Player%d" % player_index) as GameplayPlayer
        # The standalone native Garden scene must share the F5 combat rate:
        # 0.8s Health prefab default otherwise discards every second 0.32s
        # magic projectile. Only the Garden game instance is tuned here.
        player.health_component.invulnerable_time = 0.24
        player.magic_attacked.connect(_on_magic_attack)
        player.health_component.died.connect(_on_player_died.bind(player_index))
        player.health_component.changed.connect(_on_health_display_changed)
        # The shared GameplayPlayer now owns Eva's single FireHazard and
        # FallDamage. Never attach a duplicate sensor or second DoT callback.
        _initial_player_positions[player_index] = player.global_position
        _initialize_optional_legacy_health(player)
    _update_health_display()


func _on_magic_attack(_player_index: int, player: GameplayPlayer) -> void:
    if _round_finished or not player.health_component.is_alive():
        return
    var bolt := GameplayGardenMagicBolt.new()
    $Projectiles.add_child(bolt)
    bolt.initialize(player)



func _on_player_died(loser_index: int) -> void:
    if _round_finished:
        return
    _round_finished = true
    $GardenMechanics.round_active = false
    # After a round is over, pending projectiles must not inflict late hits.
    for projectile in $Projectiles.get_children():
        projectile.set_physics_process(false)
        projectile.queue_free()
    var winner_index := 3 - loser_index
    var status := get_node_or_null("HUD/Status") as Label
    if status != null:
        status.text = "P%d WINS ROUND • awaiting match-controller handoff" % winner_index
    player_defeated.emit(loser_index, winner_index)



## Minimal stand-alone HUD for Garden playtests, not Angela's shared
## match/win-screen UI. The HP values always come from Eva's Health.
func _on_health_display_changed(_hp: int, _max_hp: int) -> void:
    _update_health_display()


func _update_health_display() -> void:
    var label := get_node_or_null("HUD/PlayerHealth") as Label
    if label == null:
        return
    var p1 := $Player1 as GameplayPlayer
    var p2 := $Player2 as GameplayPlayer
    label.text = "P1  %d / %d HP     P2  %d / %d HP" % [
        p1.health_component.hp, p1.health_component.max_hp,
        p2.health_component.hp, p2.health_component.max_hp]


## Single, reusable scene contract for Angela to call at the start of a
## rematch. Angela still owns the three-round scores and menu/navigation.
## This restores ALL local gameplay state instead of only Garden props.
func prepare_new_round() -> void:
    _round_finished = true  # freeze hit resolution during the reset
    $GardenMechanics.round_active = false
    for projectile in $Projectiles.get_children():
        projectile.set_physics_process(false)
        projectile.queue_free()
    $GardenMechanics.reset_garden_for_round()
    for index in [1, 2]:
        var player := get_node("Player%d" % index) as GameplayPlayer
        player.global_position = _initial_player_positions[index]
        player.velocity = Vector2.ZERO
        player.facing = 1 if index == 1 else -1
        player._sync_sprite_facing()
        player.motor.reset()
        player.dash.reset()
        player.platform_drop.reset(player)
        player.hazard.reset()
        player.fall_damage.reset(player)
        # A fresh round must also reset the existing Spark emitter,
        # otherwise an already-lit flash/cooldown leaks between rounds.
        player.spark._cooldown_remaining = 0.0
        player.spark._flash_remaining = 0.0
        player.spark.queue_redraw()
        player.health_component.reset()
        # Restore idle source Art after the authored Ninja KO animation.
        player.sprite.rotation = 0.0
        player.sprite.modulate = Color.WHITE
        player._hurt_pose_seconds = 0.0
        player._spark_art_pose_remaining = 0.0
        player._update_character_sprite(false)
        player._magic_cooldown = 0.0
        _legacy_health_carry[index] = 0.0
        _on_authoritative_health_changed(
            player.health_component.hp, player.health_component.max_hp, player)
    _round_finished = false
    $GardenMechanics.round_active = true
    _update_health_display()


## Eva player-owned fire and fall sensors are active in both approved arenas.
## Older Garden-only adapters were intentionally removed to prevent applying
## DoT twice or registering two independent landing sensors.
func _physics_process(_delta: float) -> void:
    # Keep the Austin numeric alias in sync if old item code modifies it.
    for idx in [1, 2]:
        _sync_optional_legacy_damage(get_node("Player%d" % idx) as GameplayPlayer)


func _has_legacy_numeric_hp(player: GameplayPlayer) -> bool:
    if not player.has_method("take_damage"):
        return false
    for item in player.get_property_list():
        if item.get("name","") == "health":
            return true
    return false


func _initialize_optional_legacy_health(player: GameplayPlayer) -> void:
    if not _has_legacy_numeric_hp(player):
        return
    var index := player.player_index
    _legacy_health_last[index] = float(player.health_component.hp)
    _legacy_health_carry[index] = 0.0
    player.health_component.changed.connect(_on_authoritative_health_changed.bind(player))
    _on_authoritative_health_changed(
        player.health_component.hp, player.health_component.max_hp, player)


func _on_authoritative_health_changed(hp: int, max_hp: int, player: GameplayPlayer) -> void:
    if not _has_legacy_numeric_hp(player):
        return
    # Austin's deprecated HUD fields mirror Eva rather than replacing it.
    player.set("max_health", float(max_hp))
    player.set("health", float(hp))
    _legacy_health_last[player.player_index] = float(hp)
    if player.has_method("_update_health_label"):
        player.call("_update_health_label")


func _sync_optional_legacy_damage(player: GameplayPlayer) -> void:
    if not _has_legacy_numeric_hp(player):
        return
    var index := player.player_index
    var previous: float = float(_legacy_health_last.get(index,player.health_component.hp))
    var current: float = float(player.get("health"))
    if absf(previous-current) < 0.0001:
        return
    var carry := float(_legacy_health_carry.get(index,0.0))
    if current < previous:
        carry += previous - current
        var damage := floori(carry + 0.0001)
        carry -= float(damage)
        if damage > 0:
            player.health_component.take_damage(damage)
    else:
        carry = 0.0
        var healing := floori(current-previous)
        if healing > 0:
            player.health_component.heal(healing)
    _legacy_health_carry[index] = carry
    # Keep even sub-1 fractional legacy damage in the ledger, not a
    # divergent visual HP bar. Eva changes update the mirror via signal.
    _on_authoritative_health_changed(
        player.health_component.hp,player.health_component.max_hp,player)
>>>>>>> main
