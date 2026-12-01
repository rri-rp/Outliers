extends Node2D
# Newtown set piece: a crate that is built, can be torn down, and is
# rebuilt. Attack it to destroy it (rubble remains). It rebuilds after
# 5 seconds, or immediately when the player presses R.
#
# L2 breach objectives reuse this script with auto_rebuild=false and a
# higher max_hp: objectives stay down once broken.

signal destroyed
signal rebuilt

var hp: float = 30.0
var max_hp: float = 30.0
var alive: bool = true
var rebuild_timer: float = 0.0
var auto_rebuild: bool = true

@onready var crate_sprite: Sprite2D = $CrateSprite
@onready var rubble_sprite: Sprite2D = $RubbleSprite


func _physics_process(delta: float) -> void:
	if not alive and auto_rebuild and rebuild_timer > 0.0:
		rebuild_timer -= delta
		if rebuild_timer <= 0.0:
			rebuild_now()


func take_damage(amount: float) -> void:
	if not alive:
		return
	hp -= amount
	if hp <= 0.0:
		alive = false
		crate_sprite.visible = false
		rubble_sprite.visible = true
		rebuild_timer = 5.0 if auto_rebuild else 0.0
		destroyed.emit()


func rebuild_now() -> void:
	if alive:
		return
	hp = max_hp
	alive = true
	crate_sprite.visible = true
	rubble_sprite.visible = false
	rebuild_timer = 0.0
	rebuilt.emit()


func reset() -> void:
	hp = max_hp
	alive = true
	crate_sprite.visible = true
	rubble_sprite.visible = false
	rebuild_timer = 0.0
