<<<<<<< HEAD
## Source Piskel stage reconstruction: exact 2x integer pixel scale, preserving
## art's original aspect and source colors with separate breakable plant layers.
extends Node2D

const STAGE: Texture2D = preload("res://gameplay/garden/art_generated/garden_stage_background.png")

func _draw() -> void:
    draw_texture(STAGE, Vector2.ZERO)
=======
## Native Art Team Garden pixels scaled by nearest filtering to our battle viewport.
extends Node2D
const IMAGE: Texture2D = preload("res://gameplay/art_team/exported/garden.png")

func _draw() -> void:
    draw_texture_rect(IMAGE, Rect2(0, 0, 960, 540), false)
>>>>>>> suwen/full-game-integration-20261114
