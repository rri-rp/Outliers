extends Node2D
# Training dummy: a slow training bot that advances on the player and
# deals touch damage. It exists so push, slow, and Harden are observable:
# Kika's Impulse pushes it, Lighten/Weigh slows and weakens it, Tensile's
# Harden reduces the touch damage it deals.
# This is a test target, NOT a canon character.

signal defeated

var target: Node2D = null
var hp: float = 100.0
var max_hp: float = 100.0
var alive: bool = true
var enabled: bool = true
var speed: float = 60.0
var touch_damage: float = 5.0
var touch_cooldown: float = 0.0
var slow_timer: float = 0.0
var slow_speed_mult: float = 1.0
var slow_damage_mult: float = 1.0
var respawn_timer: float = 0.0
var spawn_position: Vector2 = Vector2.ZERO

@onready var sprite: Sprite2D = $Sprite


func _ready() -> void:
    spawn_position = position


func _physics_process(delta: float) -> void:
    if not enabled:
        return
    if not alive:
        if respawn_timer > 0.0:
            respawn_timer -= delta
            if respawn_timer <= 0.0:
                respawn()
        return
    touch_cooldown = max(0.0, touch_cooldown - delta)
    if slow_timer > 0.0:
        slow_timer -= delta
        if slow_timer <= 0.0:
            slow_speed_mult = 1.0
            slow_damage_mult = 1.0
    if target == null:
        return
    var to_target = target.position - position
    var dist = to_target.length()
    if dist > 40.0:
        position += to_target.normalized() * speed * slow_speed_mult * delta
    elif touch_cooldown <= 0.0:
        if target.has_method("take_damage"):
            target.take_damage(touch_damage * slow_damage_mult)
        touch_cooldown = 1.0


func take_damage(amount: float, _from_position: Vector2 = Vector2.ZERO) -> void:
    if not alive:
        return
    hp -= amount
    if hp <= 0.0:
        alive = false
        visible = false
        respawn_timer = 1.5
        defeated.emit()


func push_from(from_position: Vector2, amount: float) -> void:
    if not alive:
        return
    var dir = position - from_position
    if dir.length() > 0.0:
        position += dir.normalized() * amount


func apply_slow(duration: float, speed_mult: float, damage_mult: float) -> void:
    slow_timer = duration
    slow_speed_mult = speed_mult
    slow_damage_mult = damage_mult


func respawn() -> void:
    hp = max_hp
    alive = true
    visible = true
    position = spawn_position
    slow_timer = 0.0
    slow_speed_mult = 1.0
    slow_damage_mult = 1.0


func reset() -> void:
    respawn_timer = 0.0
    respawn()
