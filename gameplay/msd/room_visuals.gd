## Original pixel-painted backdrop for Property Damage's living room test.
## No collision dependencies: floor, walls, furniture platforms are separate.
extends Node2D

const ROOM_ART: Texture2D = preload("res://gameplay/msd/art/living_room_pixel.png")
const WINDOW_ART: Texture2D = preload("res://gameplay/msd/art/window.png")
const BURNT_TABLE: Texture2D = preload("res://gameplay/msd/art/burnt/table.png")
const BURNT_SHELF: Texture2D = preload("res://gameplay/msd/art/burnt/bookshelf.png")
const TABLE_WALL: Texture2D = preload("res://gameplay/msd/art/burnt/table_wall.png")
const SHELF_WALL: Texture2D = preload("res://gameplay/msd/art/burnt/bookshelf_wall.png")

var _table_burnt := false
var _shelf_burnt := false


func _ready() -> void:
	var furniture := get_node("../MaterialGrid/FurnitureFireLayer") as GameplayFurnitureFireLayer
	furniture.object_destroyed.connect(_on_furniture_destroyed)
	furniture.bookshelf_scorched.connect(_on_bookshelf_scorched)


func _on_furniture_destroyed(id: String) -> void:
	if id == "TABLE":
		_table_burnt = true
		queue_redraw()


func _on_bookshelf_scorched() -> void:
	_shelf_burnt = true
	queue_redraw()


func _draw() -> void:
	draw_texture(ROOM_ART, Vector2.ZERO)
	# The separate window covers the original window and its baked-in plant.
	draw_texture_rect(WINDOW_ART, Rect2(82, 80, 162, 124), false)
	# The source room baked its wall clock into the wallpaper. Cover that
	# original tile with an adjacent strip of the same wall so the movable
	# clock in WorldItems can actually leave the wall when picked up.
	draw_texture_rect_region(ROOM_ART, Rect2(786, 92, 98, 98), Rect2(578, 92, 98, 98))
	if _table_burnt:
		draw_texture(TABLE_WALL, Vector2(364, 404))
		draw_texture_rect(BURNT_TABLE, Rect2(374, 404, 226, 94), false)
	if _shelf_burnt:
		draw_texture(SHELF_WALL, Vector2(144, 338))
		for x in [144, 240]:
			draw_texture_rect(BURNT_SHELF, Rect2(x, 338, 96, 160), false)
