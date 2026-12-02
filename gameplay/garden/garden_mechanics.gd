<<<<<<< HEAD
## Garden-only implementation of the existing Design document.
## Reuses GameplayPlayer, Eva's Health, main's prop-flight helper and
## Ethan's public MaterialGrid API; does not edit their source files.
extends Node2D

## Read-only original Art Team pixels: rose petals, stems and thorns are
## part of the 426x286 Piskel background, not separate alpha-only assets.
const GARDEN_BACKGROUND: Texture2D = preload(
    "res://gameplay/garden/original_art_parts/garden_without_dynamic_props.png")
const ROSE_WORLD_SCALE := 2.0
const ROSE_WORLD_OFFSET := Vector2(54.0, -16.0)

const BIRD_FRAMES: Array[Texture2D] = [
    preload("res://gameplay/art_team/exported/bird_drop_0.png"),
    preload("res://gameplay/art_team/exported/bird_drop_1.png"),
    preload("res://gameplay/art_team/exported/bird_drop_2.png")
]

# World coords derived from original 426x286 Garden Piskel at x2,
# offset (54,-16). Tree drawing has high and low brown hollow entrances.
const TREE_LOWER := Vector2(752, 423)
const TREE_UPPER := Vector2(756, 146)
const TREE_LOWER_EXIT := Vector2(752, 440)
const TREE_UPPER_EXIT := Vector2(700, 232)
const HOSE_ART_ORIGIN := Vector2(580, 465)

# Document says "occasionally" without an interval; keep tuning editable.
@export_range(1.0, 30.0, 0.1) var bird_drop_interval: float = 5.0
# Design has "(?)" on hose damage. Playable 1HP/s default, inspector toggle
# allows Design to reject it without changing Austin/Eva code.
@export var tentative_hose_damage_enabled: bool = true
@export var hose_duration_seconds: float = 10.0
@export var hose_damage_per_second: int = 1

var _bird: Sprite2D
var _hose_end: GameplayGardenThrowable
var _bird_time: float = 0.0
var _bird_drop_timer: float = 0.0
var apples_dropped: int = 0
var _hose_owner: GameplayPlayer = null
var hose_seconds_left: float = 0.0
var _hose_damage_clock: float = 0.0
var _portal_cooldown: Dictionary = {}
var _held_throwables: Dictionary = {}
var _initial_throwable_positions: Dictionary = {}
var last_action: String = ""
## Scene-local round gate; Angela controls when a new round starts.
var round_active: bool = true
var _initial_grid_materials: Array[Array] = []
var _fence_burn_elapsed: Dictionary = {}
var _fence_occupied_cells: Dictionary = {}
var _destroyed_by_player := {1: 0, 2: 0}
var _fractional_damage_by_player := {1: 0.0, 2: 0.0}

@onready var arena: Node2D = get_parent() as Node2D
@onready var grid: MaterialGrid = arena.get_node("MaterialGrid") as MaterialGrid


func _ready() -> void:
    _bird_drop_timer = bird_drop_interval
    for idx in 8:
        var fence := GameplayGardenFenceSegment.new()
        fence.name = "Fence%02d" % (idx + 1)
        fence.segment_index = idx
        arena.get_node("Fences").add_child(fence)
        fence.damaged.connect(_on_fence_damaged)
        fence.destroyed.connect(_on_fence_destroyed)
        _fence_burn_elapsed[idx] = 0.0
    for index in [1, 2]:
        (arena.get_node("Player%d" % index) as GameplayPlayer).interact_pressed.connect(_on_player_interact)
    # Source-pixel ROIs follow the REAL painted upper arch and the two
    # distinct lower rose stems. No invisible rectangular hazard wall.
    # Rects are disjoint to avoid a player taking 2x5 HP at ROI seams.
    var rose_art := GARDEN_BACKGROUND.get_image()
    for spec in [
        {"name":"UpperRoseThorns","source":Rect2i(0, 44, 176, 67)},
        {"name":"LeftRoseThorns","source":Rect2i(8, 111, 41, 81)},
        {"name":"RightRoseThorns","source":Rect2i(128, 111, 47, 134)}
    ]:
        _make_rose_contact(spec, rose_art)
    # Two source-matched mushroom tokens and two temporary gnomes.
    _make_throwable(GameplayGardenThrowable.Kind.MUSHROOM, Vector2(417, 435), "Mushrooms1", 0)
    _make_throwable(GameplayGardenThrowable.Kind.MUSHROOM, Vector2(477, 435), "Mushrooms2", 1)
    _make_throwable(GameplayGardenThrowable.Kind.GNOME, Vector2(311, 452), "Gnome1")
    _make_throwable(GameplayGardenThrowable.Kind.GNOME, Vector2(648, 452), "Gnome2")
    # The nozzle is both a pick-up-able sprayer and an Austin-compatible
    # throwable. Visual pixels come directly from the Art Team Garden.
    _hose_end = _make_throwable(GameplayGardenThrowable.Kind.HOSE_END,
        HOSE_ART_ORIGIN, "HoseEnd")
    _bird = Sprite2D.new()
    _bird.name = "ArtTeamBird"
    _bird.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    _bird.scale = Vector2(1.6, 1.6)
    _bird.texture = BIRD_FRAMES[0]
    _bird.position = Vector2(664, 128)
    add_child(_bird)
    _seed_source_fuel()
    _capture_original_grid()


func _is_rose_art_pixel(color: Color) -> bool:
    if color.a8 == 0:
        return false
    # Exact Piskel palette — rose-red flowers, green vines and skin-color
    # thorns. Black, transparent sky, green fence and grass are NOT hazards.
    return (color.r8 == 226 and color.g8 == 41 and color.b8 == 22
        or color.r8 == 0 and color.g8 == 109 and color.b8 == 0
        or color.r8 == 212 and color.g8 == 155 and color.b8 == 124)


func _make_rose_contact(spec: Dictionary, source_art: Image) -> void:
    var crop: Rect2i = spec["source"]
    var area := Area2D.new()
    area.name = str(spec["name"])
    # Area-only channel, never a solid wall or a magic projectile target.
    area.collision_layer = 8
    area.collision_mask = 2  # Both players only
    var mask := Image.create(crop.size.x, crop.size.y, false, Image.FORMAT_RGBA8)
    mask.fill(Color.TRANSPARENT)
    var tinted_pixels := 0
    for y in crop.size.y:
        for x in crop.size.x:
            var sx := crop.position.x + x
            var sy := crop.position.y + y
            var color := source_art.get_pixel(sx, sy)
            var on_rose := _is_rose_art_pixel(color)
            # The supplied roses use a one-pixel BLACK outline. Include
            # only immediately adjacent opaque outline pixels; never fill
            # sky holes or sweep in the similarly colored fence/grass.
            if not on_rose and color.a8 == 255 and color.r8 == 0                     and color.g8 == 0 and color.b8 == 0:
                for offset: Vector2i in [
                    Vector2i(0,-1), Vector2i(0,1),
                    Vector2i(-1,0), Vector2i(1,0)
                ]:
                    var nx: int = sx + offset.x
                    var ny: int = sy + offset.y
                    if nx < crop.position.x or nx >= crop.end.x                             or ny < crop.position.y or ny >= crop.end.y:
                        continue
                    if _is_rose_art_pixel(source_art.get_pixel(nx, ny)):
                        on_rose = true
                        break
            if on_rose:
                tinted_pixels += 1
                mask.set_pixel(x, y, Color.WHITE)
    var bitmap := BitMap.new()
    bitmap.create_from_image_alpha(mask)
    var outlines := bitmap.opaque_to_polygons(
        Rect2i(Vector2i.ZERO, crop.size), 0.55)
    var accepted := 0
    for outline: PackedVector2Array in outlines:
        if outline.size() < 3:
            continue
        var shape := CollisionPolygon2D.new()
        shape.name = "PiskelRosePixels%d" % accepted
        shape.polygon = outline
        shape.position = ROSE_WORLD_OFFSET + Vector2(crop.position) * ROSE_WORLD_SCALE
        shape.scale = Vector2.ONE * ROSE_WORLD_SCALE
        area.add_child(shape)
        accepted += 1
    area.set_meta("source_pixels", tinted_pixels)
    area.set_meta("source_rect", crop)
    area.set_meta("polygon_count", accepted)
    arena.get_node("RoseThorns").add_child(area)
    area.body_entered.connect(_on_rose_body_entered)

    # The painted TOP of the rose gate was previously only an Area2D:
    # a player could physically tunnel through its visible upper beam.
    # Build a solid only for that actual Piskel arch, never a sky-filling
    # rectangle. Design specifies 5HP on touching side rose stems, but
    # NOT solid walls there. A regression review proved making the lower
    # stems solid blocks normal Garden PvP shots/round completion.
    # Keep those lower stems as *contact-only* Area2Ds.
    if spec["name"] != "UpperRoseThorns":
        return
    var gate := StaticBody2D.new()
    gate.name = str(spec["name"]) + "OriginalPixelSolids"
    gate.collision_layer = 1
    gate.collision_mask = 0
    gate.add_to_group("garden_rose_gate_solids")
    for outline: PackedVector2Array in outlines:
        if outline.size() < 3:
            continue
        var wall := CollisionPolygon2D.new()
        wall.name = "PaintedGateShape%d" % gate.get_child_count()
        wall.polygon = outline
        wall.position = ROSE_WORLD_OFFSET + Vector2(crop.position) * ROSE_WORLD_SCALE
        wall.scale = Vector2.ONE * ROSE_WORLD_SCALE
        gate.add_child(wall)
    arena.get_node("RoseGateSolids").add_child(gate)


func _on_rose_body_entered(body: Node2D) -> void:
    if not round_active:
        return
    var player := body as GameplayPlayer
    if player == null:
        return
    # Design: EXACTLY five damage on thorn contact. Eva controls invulnerability.
    if player.health_component.take_damage(5):
        _show_status("P%d • ROSE THORNS: -5 HP" % player.player_index)


func _on_fence_damaged(segment: int, remaining_hp: int, attacker: int) -> void:
    _show_status("P%d • FENCE %d  %d/4 HP" % [attacker, segment, remaining_hp])


## Design: destroying a property awards 5% to the attack multiplier.
## Eva stores integer HP, so retain fractional damage for later attacks:
## 10.5 + 10.5 applies 10 + 11, not 10 + 10 or 11 + 11.
func _on_fence_destroyed(_segment: int, attacker: int) -> void:
    if not _destroyed_by_player.has(attacker):
        return
    _destroyed_by_player[attacker] += 1
    _show_status("P%d • PROPERTY DESTROYED • +5%% ATTACK" % attacker)


func damage_for_player_attack(attacker: int) -> int:
    var bonus: float = float(_destroyed_by_player.get(attacker, 0)) * 0.05
    var amount: float = 10.0 * (1.0 + bonus) + float(_fractional_damage_by_player.get(attacker, 0.0))
    var whole := floori(amount + 0.00001)
    _fractional_damage_by_player[attacker] = amount - float(whole)
    return whole


func _capture_original_grid() -> void:
    _initial_grid_materials.clear()
    for x in grid.width:
        var column: Array = []
        for y in grid.height:
            column.append(grid.get_cell_material(x,y))
        _initial_grid_materials.append(column)


func _restore_original_grid() -> void:
    # Restore every cell, not only the handful of painted wood points.
    # This clears residual burning/ash after a round even at arbitrary
    # cells while leaving Ethan's MaterialGrid storage untouched.
    for x in grid.width:
        for y in grid.height:
            grid.set_cell_material(x, y, _initial_grid_materials[x][y])


func _make_throwable(kind: GameplayGardenThrowable.Kind, at: Vector2, label: String,
        mushroom_index: int = 0) -> GameplayGardenThrowable:
    var item := GameplayGardenThrowable.new()
    item.name = label
    item.kind = kind
    item.mushroom_source_index = mushroom_index
    item.position = at
    arena.get_node("Throwables").add_child(item)
    item.impact_feedback.connect(_on_garden_throw_impact.bind(item.name))
    _initial_throwable_positions[label] = at
    return item


func _on_garden_throw_impact(player_index: int, exact_damage: float,
        applied_hp: int, blocked: bool, source_name: String) -> void:
    if not round_active:
        return
    if blocked:
        _show_status("%s HIT P%d • EVA INVULNERABILITY (NO DAMAGE)" % [
            source_name, player_index])
        return
    var target := arena.get_node_or_null("Player%d" % player_index) as GameplayPlayer
    if target == null:
        return
    var fraction: float = float(target.health_component.get_meta(
        "design_throw_fraction", 0.0))
    _show_status("%s HIT P%d • %.2f HP EXACT • -%d DISPLAY HP • %.2f BANKED" % [
        source_name, player_index, exact_damage, applied_hp, fraction])


func _seed_source_fuel() -> void:
    # Ethan's existing grid is the ONLY fire store. This only registers
    # the original painted tree/rose/fence as wood at a handful of points.
    for point in [Vector2(188, 359), Vector2(357, 334),
        Vector2(711, 294), Vector2(755, 394), Vector2(665, 195)]:
        _set_wood_at(point)
    for item in arena.get_node("Throwables").get_children():
        # Make each of the authored throwable locations flammable without
        # duplicating Ethan's grid storage or Austin's item implementation.
        _set_wood_at(item.global_position)
    for segment in arena.get_node("Fences").get_children():
        var fence := segment as GameplayGardenFenceSegment
        var footprint := fence.occupied_fire_cells(grid)
        _fence_occupied_cells[fence.segment_index] = footprint
        for cell: Vector2i in footprint:
            grid.set_cell_material(cell.x, cell.y, MaterialGrid.Materials.WOOD)


func _set_wood_at(world: Vector2) -> void:
    var cell := grid.world_to_cell(world)
    if grid.in_bounds(cell.x, cell.y):
        grid.set_cell_material(cell.x, cell.y, MaterialGrid.Materials.WOOD)


func _on_player_interact(player_index: int, player: GameplayPlayer) -> void:
    if not round_active or not is_instance_valid(player):
        return
    if _try_tree_hole(player_index, player):
        return
    if _hose_owner == player:
        if is_instance_valid(_hose_end):
            _hose_end.throw_from(player)
        _release_hose()
        _show_status("P%d • THREW HOSE END" % player_index)
        return
    # Existing held items get thrown before another item is picked up.
    var carried := _held_throwables.get(player_index) as GameplayGardenThrowable
    if is_instance_valid(carried) and carried.carried_by == player:
        if carried.throw_from(player):
            _held_throwables.erase(player_index)
            _show_status("P%d • THREW %s" % [player_index, carried.name])
        return
    if _hose_owner == null and is_instance_valid(_hose_end) and _hose_end.can_pick_up(player):
        if _hose_end.pick_up(player):
            _hose_owner = player
            hose_seconds_left = hose_duration_seconds
            _hose_damage_clock = 0.0
            _show_status("P%d • WATER HOSE • 10s" % player_index)
        return
    var nearest: GameplayGardenThrowable = null
    var best_distance := INF
    for item: GameplayGardenThrowable in arena.get_node("Throwables").get_children():
        if not item.can_pick_up(player):
            continue
        var distance := item.global_position.distance_to(player.global_position)
        if distance < best_distance:
            best_distance = distance
            nearest = item
    if nearest != null and nearest.pick_up(player):
        _held_throwables[player_index] = nearest
        _show_status("P%d • PICKED UP %s" % [player_index, nearest.name])


func _try_tree_hole(index: int, player: GameplayPlayer) -> bool:
    if float(_portal_cooldown.get(index, 0.0)) > 0.0:
        return false
    var near_bottom := player.global_position.distance_to(TREE_LOWER) < 79.0
    var near_top := player.global_position.distance_to(TREE_UPPER_EXIT) < 75.0
    if not near_bottom and not near_top:
        return false
    player.global_position = TREE_UPPER_EXIT if near_bottom else TREE_LOWER_EXIT
    player.velocity = Vector2.ZERO
    player.motor.reset()
    _portal_cooldown[index] = 0.55
    _show_status("P%d • TREE HOLE %s" % [index, "UP" if near_bottom else "DOWN"])
    return true


func _physics_process(delta: float) -> void:
    if not round_active:
        return
    for index in _portal_cooldown.keys():
        _portal_cooldown[index] = maxf(0.0, float(_portal_cooldown[index]) - delta)
    _tick_fence_fire(delta)
    _bird_time += delta
    if _bird != null:
        _bird.texture = BIRD_FRAMES[int(_bird_time * 7.0) % BIRD_FRAMES.size()]
        # Bird visibly departs from the Art Team's tree, then returns.
        _bird.position = Vector2(664.0 + 165.0 * sin(_bird_time * 0.45),
            124.0 + 11.0 * sin(_bird_time * 1.2))
    _bird_drop_timer -= delta
    if _bird_drop_timer <= 0.0:
        _bird_drop_timer += bird_drop_interval
        _drop_apple()
    if _hose_owner != null:
        # Fire may destroy Austin's newer item while it is carried.
        # A destroyed hose must never keep spraying after it is gone.
        var hose_broken := not is_instance_valid(_hose_end) or _hose_end.consumed
        if not hose_broken and _hose_end.has_method("ignite"):
            hose_broken = bool(_hose_end.get("destroyed_item"))
        if hose_broken:
            _release_hose()
            return
        hose_seconds_left = maxf(0.0, hose_seconds_left - delta)
        if hose_seconds_left <= 0.0 or not is_instance_valid(_hose_owner):
            _release_hose()
        else:
            _hose_spray(delta)
            queue_redraw()


## Design: all properties are flammable, and sustained fire removes 1 HP
## every 3 seconds. Reuse the active Ethan cell state; do not invent a
## second fire simulation. This rule is scoped to Garden-owned fences.
func _tick_fence_fire(delta: float) -> void:
    for fence: GameplayGardenFenceSegment in arena.get_node("Fences").get_children():
        var index := fence.segment_index
        if fence.destroyed_segment:
            _fence_burn_elapsed[index] = 0.0
            continue
        var any_fire := false
        for cell: Vector2i in _fence_occupied_cells.get(index, []):
            if grid.is_burning(cell.x, cell.y):
                any_fire = true
                break
        if not any_fire:
            _fence_burn_elapsed[index] = 0.0
            continue
        var duration := float(_fence_burn_elapsed.get(index, 0.0)) + delta
        while duration >= 3.0 and not fence.destroyed_segment:
            duration -= 3.0
            fence.take_hit(0)  # ignition owner is unknown: no guessed PVP bonus
        _fence_burn_elapsed[index] = duration


func _drop_apple() -> void:
    if _bird == null:
        return
    # Limit ordinary uncollected objects, never delete a player's held item.
    var apples := 0
    for item: GameplayGardenThrowable in arena.get_node("Throwables").get_children():
        if item.kind == GameplayGardenThrowable.Kind.APPLE:
            if item.consumed:
                item.queue_free()  # do not exhaust the apple cap with invisible hits
                continue
            apples += 1
    if apples >= 6:
        # "Occasionally drops apples" must continue throughout a round.
        # Recycle the oldest unheld apple instead of letting the bird stop
        # forever. Never delete an apple currently carried by either player.
        var recyclable: GameplayGardenThrowable = null
        for item: GameplayGardenThrowable in arena.get_node("Throwables").get_children():
            if item.kind == GameplayGardenThrowable.Kind.APPLE and not item.consumed and item.carried_by == null:
                recyclable = item
                break
        if recyclable == null:
            return  # both players holding apples: preserve ownership
        recyclable.queue_free()
    var apple := _make_throwable(GameplayGardenThrowable.Kind.APPLE,
        _bird.position + Vector2(0, 26), "Apple%02d" % (apples_dropped + 1))
    apple.flying = true
    apple.flight_velocity = Vector2(0, 84)
    _initial_throwable_positions.erase(apple.name)
    apples_dropped += 1


func _hose_spray(delta: float) -> void:
    var at := _hose_origin()
    var facing := float(_hose_owner.facing)
    var finish := at + Vector2(facing * 192.0, -12.0)
    for step in range(15):
        var p := at.lerp(finish, float(step) / 14.0)
        var cell := grid.world_to_cell(p)
        if grid.in_bounds(cell.x, cell.y) and grid.is_burning(cell.x, cell.y):
            grid.extinguish(cell.x, cell.y)  # upstream API, never duplicate fire grid
    if not tentative_hose_damage_enabled:
        return
    _hose_damage_clock += delta
    if _hose_damage_clock < 1.0:
        return
    _hose_damage_clock -= 1.0
    var other_index := 2 if _hose_owner.player_index == 1 else 1
    var other := arena.get_node("Player%d" % other_index) as GameplayPlayer
    var forward_distance := (other.global_position.x - at.x) * facing
    if forward_distance >= 0.0 and forward_distance <= 192.0 and absf(other.global_position.y - at.y) <= 35.0:
        other.health_component.take_damage(hose_damage_per_second)


func _hose_origin() -> Vector2:
    if _hose_owner == null:
        return HOSE_ART_ORIGIN
    return _hose_owner.global_position + Vector2(float(_hose_owner.facing) * 26.0, -22.0)


func _release_hose() -> void:
    if is_instance_valid(_hose_end) and _hose_end.carried_by != null:
        # The original 10-second Design window is over. The hose head
        # drops through the shared prop physics unless E/Shift threw it.
        _hose_end.carried_by = null
        _hose_end.flying = true
        _hose_end.flight_velocity = Vector2.ZERO
    _hose_owner = null
    hose_seconds_left = 0.0
    _hose_damage_clock = 0.0
    queue_redraw()


## Optional handoff for Angela's round/rematch controller: restore this
## Garden's local destructibles and items without modifying her loop.
func reset_garden_for_round() -> void:
    for fence: GameplayGardenFenceSegment in arena.get_node("Fences").get_children():
        fence.restore()
    for item: GameplayGardenThrowable in arena.get_node("Throwables").get_children():
        if item.kind == GameplayGardenThrowable.Kind.APPLE:
            item.queue_free()
            continue
        item.carried_by = null
        item.flying = false
        item.flight_velocity = Vector2.ZERO
        item.scorched = false
        item.consumed = false
        item.restore_garden_fire_state()
        item.visible = true
        item.last_thrower_index = 0
        item._impact_spent = false
        item._reset_resting()
        item.global_position = _initial_throwable_positions[item.name]
    _held_throwables.clear()
    _portal_cooldown.clear()
    _release_hose()
    _bird_time = 0.0
    _bird_drop_timer = bird_drop_interval
    apples_dropped = 0
    _restore_original_grid()
    _fence_burn_elapsed.clear()
    for idx in 8:
        _fence_burn_elapsed[idx] = 0.0
    _destroyed_by_player = {1: 0, 2: 0}
    _fractional_damage_by_player = {1: 0.0, 2: 0.0}
    round_active = true
    _show_status("GARDEN READY • E / SHIFT: INTERACT")


func _show_status(message: String) -> void:
    last_action = message
    var status := arena.get_node_or_null("HUD/Status") as Label
    if status != null:
        status.text = message


func _draw() -> void:
    if _hose_owner == null:
        return
    # Debug spray particles only. Art Team has not supplied a standalone
    # hose jet texture; the nozzle itself is painted into garden.piskel.
    var at := _hose_origin()
    var face := float(_hose_owner.facing)
    for i in range(14):
        var point := at + Vector2(face * float(13 * i), sin(_bird_time * 15.0 + float(i)) * 5.0)
        draw_rect(Rect2(point, Vector2(5.0, 3.0)), Color("#7fcddd"))
=======
## Garden-specific interactable mechanics:
## tree holes = crouch cover; hose = extinguish Simulation grid;
## gnomes = shootable fragile items; flying birds = dodgeable droppings.
## Rendered by Godot drawing primitives and original Art Team bird pixel frames.
extends Node2D

const BIRD_FRAMES: Array[Texture2D] = [
    preload("res://gameplay/art_team/exported/bird_drop_0.png"),
    preload("res://gameplay/art_team/exported/bird_drop_1.png"),
    preload("res://gameplay/art_team/exported/bird_drop_2.png"),
]
const HOSE := Vector2(131, 468)
const HOLES := [Vector2(685, 441), Vector2(814, 441)]
const BIRD_HEIGHT := 134.0

var bird_x: float = 115.0
var bird_direction: float = 1.0
var bird_clock: float = 0.0
var next_drop: float = 3.4
var bird_drops: Array[Dictionary] = []
var hose_time: float = 0.0
var hose_cooldown: float = 0.0
var hose_tick: float = 0.0
var hose_dir: int = 1
var cover_players: Array[int] = []

@onready var arena: Node2D = get_parent() as Node2D
@onready var grid: MaterialGrid = arena.get_node("MaterialGrid") as MaterialGrid
var tree_prop: GameplayGardenProp
@onready var manager: GameplayMatchManager = arena.get_node("MatchManager") as GameplayMatchManager


func _ready() -> void:
    z_index = 12
    call_deferred("_bind_tree")


func _bind_tree() -> void:
    tree_prop = arena.get_node_or_null("GardenItems/Tree") as GameplayGardenProp
    for index in 2:
        var gnome := GameplayGardenGnome.new()
        gnome.name = "Gnome%d" % (index + 1)
        gnome.position = Vector2(350.0 + float(index) * 310.0, 454.0)
        gnome.destroyed.connect(_on_gnome_destroyed.bind(gnome))
        arena.get_node("GardenItems").add_child(gnome)
    for i in 2:
        var player := arena.get_node("Player%d" % (i + 1)) as GameplayPlayer
        player.interact_pressed.connect(_on_interact)


func _on_gnome_destroyed(who: int, _gnome: GameplayGardenGnome) -> void:
    if who in [1, 2]:
        (arena.get_node("Player%d" % who) as GameplayPlayer).reward_destruction()


func _on_interact(_number: int, player: GameplayPlayer) -> void:
    if manager.round_over:
        return
    if player.global_position.distance_to(HOSE) <= 92.0 and hose_cooldown <= 0.0:
        hose_dir = player.facing
        hose_time = 4.5
        hose_cooldown = 10.0
        hose_tick = 0.0
        queue_redraw()


func _physics_process(delta: float) -> void:
    if manager.round_over or tree_prop == null:
        return
    _update_cover()
    hose_time = maxf(0.0, hose_time - delta)
    hose_cooldown = maxf(0.0, hose_cooldown - delta)
    hose_tick -= delta
    if hose_time > 0.0 and hose_tick <= 0.0:
        hose_tick = 0.13
        _extinguish_hose()
    bird_clock += delta
    bird_x += bird_direction * delta * 53.0
    if bird_x > 891.0:
        bird_x = 891.0
        bird_direction = -1.0
    elif bird_x < 72.0:
        bird_x = 72.0
        bird_direction = 1.0
    next_drop -= delta
    if next_drop <= 0.0:
        next_drop = 4.6
        bird_drops.append({
            "position": Vector2(bird_x, BIRD_HEIGHT + 22),
            "velocity": 105.0,
            "hit": false,
        })
    for drop in bird_drops:
        drop["position"] = drop["position"] + Vector2(0.0, float(drop["velocity"]) * delta)
        drop["velocity"] = minf(310.0, float(drop["velocity"]) + 260.0 * delta)
        var pos: Vector2 = drop["position"]
        if pos.y >= 469.0 or bool(drop["hit"]):
            continue
        for index in 2:
            var target := arena.get_node("Player%d" % (index + 1)) as GameplayPlayer
            if pos.distance_to(target.global_position + Vector2(0, -27)) < 19.0:
                target.take_damage(7.0)
                drop["hit"] = true
                break
    bird_drops = bird_drops.filter(func(d: Dictionary) -> bool:
        return (d["position"] as Vector2).y < 486.0 and not bool(d["hit"]))
    queue_redraw()


func _update_cover() -> void:
    cover_players.clear()
    for index in 2:
        var player_number := index + 1
        var player := arena.get_node("Player%d" % player_number) as GameplayPlayer
        var down := Input.is_action_pressed("p%d_down" % player_number)
        var inside := false
        if not tree_prop.destroyed_item and down:
            for hole in HOLES:
                if player.global_position.distance_to(hole) <= 52.0:
                    inside = true
        player.in_cover = inside
        if inside:
            cover_players.append(player_number)


func _extinguish_hose() -> void:
    # Use upstream MaterialGrid's public extinguish API, not a second grid.
    var direction := hose_dir
    for xstep in 15:
        for ystep in 3:
            var pos := HOSE + Vector2(float(xstep * 16 * direction), float(ystep * 16 - 34))
            var cell := grid.world_to_cell(pos)
            if grid.in_bounds(cell.x, cell.y) and grid.is_burning(cell.x, cell.y):
                grid.extinguish(cell.x, cell.y)


func reset_mechanics() -> void:
    bird_x = 115.0
    bird_direction = 1.0
    bird_clock = 0.0
    next_drop = 3.4
    bird_drops.clear()
    hose_time = 0.0
    hose_cooldown = 0.0
    hose_tick = 0.0
    cover_players.clear()
    for index in 2:
        (arena.get_node("Player%d" % (index + 1)) as GameplayPlayer).in_cover = false
    queue_redraw()


func _draw() -> void:
    # Hose nozzle, water droplets and pressure stream.
    draw_rect(Rect2(HOSE + Vector2(-16, -5), Vector2(25, 8)), Color("#4a9dad"))
    draw_rect(Rect2(HOSE + Vector2(7, -10), Vector2(9, 13)), Color("#bbcfd7"))
    if hose_time > 0.0:
        for i in 17:
            var dot := HOSE + Vector2(float(i * 15 * hose_dir),
                -26 + sin(float(i * 2) + bird_clock * 22.0) * 9.0)
            draw_rect(Rect2(dot, Vector2(5, 3)), Color("#85e2f4"))
    if hose_cooldown <= 0.0:
        draw_string(ThemeDB.fallback_font, HOSE + Vector2(-40, -19),
            "E / SHIFT: HOSE", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#bcf1f6"))
    # Tree hollows are cover only while a living trunk exists.
    if tree_prop != null and not tree_prop.destroyed_item:
        for hole in HOLES:
            draw_ellipse_outline(hole, Color("#27233b"))
        for player_number in cover_players:
            var player := arena.get_node("Player%d" % player_number) as GameplayPlayer
            draw_rect(Rect2(player.global_position + Vector2(-18, -65), Vector2(40, 10)),
                Color("#2e3b5e"), true)
            draw_string(ThemeDB.fallback_font, player.global_position + Vector2(-16, -57),
                "HIDDEN", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#e7dbb6"))
    var bird_frame: Texture2D = BIRD_FRAMES[int(bird_clock * 7.0) % BIRD_FRAMES.size()]
    draw_texture_rect(bird_frame, Rect2(bird_x - 21, BIRD_HEIGHT - 14, 42, 42), false)
    for drop in bird_drops:
        var p: Vector2 = drop["position"]
        draw_rect(Rect2(p + Vector2(-4, -4), Vector2(8, 8)), Color("#e3f0df"))
        draw_rect(Rect2(p + Vector2(-1, -8), Vector2(2, 4)), Color("#c2d0c8"))


func draw_ellipse_outline(at: Vector2, tint: Color) -> void:
    draw_arc(at, 18, 0.0, TAU, 25, tint, 4.0)
    draw_rect(Rect2(at + Vector2(-9, 8), Vector2(18, 7)), Color("#363349"))
>>>>>>> suwen/game-ready
