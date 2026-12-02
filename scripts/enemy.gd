extends Node2D
## Roster fighter: a pool member or the Apex boss.
## Data-driven from roster.json (kit_final=false members run a
## training-kit stand-in until their Rev 02 kits land). Advances on the
## nearest living squad member, deals touch damage up close, and fires
## its basic at range on cooldown. Bosses also call one add on a timer.
## Sprite is the training-bot stand-in, tinted by class, with a name
## label — real art arrives with Specter's batches (SP-06/SP-07).

const Current := preload("res://scripts/combat/current.gd")
var walk_velocity := Vector2.ZERO

signal defeated(char_id: String)
signal boss_add_requested

var character_id: String = ""
var data: Dictionary = {}
var is_boss: bool = false
var hp: float = 100.0
var max_hp: float = 100.0
var speed: float = 60.0
var touch_damage: float = 5.0
var basic_damage: float = 10.0
var basic_range: float = 140.0
var basic_cooldown: float = 1.6
var basic_timer: float = 0.0
var touch_cooldown: float = 0.0
var alive: bool = true
var enabled: bool = true
var squad: Array = []
var arena_bounds: Rect2 = Rect2(160, 240, 1360, 520)
var add_every_s: float = 12.0
var add_timer: float = 12.0
var slow_timer: float = 0.0
var slow_speed_mult: float = 1.0
var slow_damage_mult: float = 1.0

@onready var sprite: Sprite2D = $Sprite
var name_label: Label


func _ready() -> void:
	name_label = Label.new()
	name_label.text = character_id
	name_label.position = Vector2(-40, -118)
	name_label.add_theme_font_size_override("font_size", 13)
	name_label.add_theme_color_override("font_color", Color("#e1ebfb"))
	add_child(name_label)
	if sprite.texture == null:
		if ResourceLoader.exists("res://assets/sprites/dummy.png"):
			sprite.texture = load("res://assets/sprites/dummy.png")
		else:
			sprite.texture = _placeholder_texture()


func _placeholder_texture() -> Texture2D:
	var img := Image.create(64, 96, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.75, 0.78, 0.82))
	var dark := Color(0.4, 0.43, 0.48)
	for x in range(64):
		for y in [0, 1, 94, 95]:
			img.set_pixel(x, y, dark)
	for x in [0, 1, 62, 63]:
		for y in range(96):
			img.set_pixel(x, y, dark)
	return ImageTexture.create_from_image(img)


func setup(char_id: String, kit: Dictionary, hp_mult: float, dmg_mult: float, boss: bool, boss_hp: float, boss_damage: float, boss_speed: float) -> void:
	character_id = char_id
	data = kit
	is_boss = boss
	var basic: Dictionary = kit.get("basic", {})
	if boss:
		max_hp = boss_hp
		touch_damage = boss_damage
		speed = boss_speed
		basic_damage = boss_damage * 1.2
		basic_range = 180.0
	else:
		max_hp = float(kit.get("hp", 100)) * hp_mult
		touch_damage = 5.0 * dmg_mult
		speed = float(kit.get("speed", 170)) * 0.35
		basic_damage = float(basic.get("damage", 10)) * dmg_mult
		basic_range = float(basic.get("range_px", 100))
		basic_cooldown = float(basic.get("cooldown_s", 1.6))
	hp = max_hp
	basic_timer = 0.0
	touch_cooldown = 0.0
	add_timer = add_every_s
	if is_instance_valid(name_label):
		name_label.text = String(kit.get("name", char_id))
	if is_instance_valid(sprite):
		var tier := String(kit.get("tier", "Standard"))
		if is_boss:
			sprite.modulate = Color(1.0, 0.55, 0.55)
			sprite.scale = Vector2(1.9, 1.9)
		elif tier == "Apex":
			sprite.modulate = Color(1.0, 0.55, 0.55)
		elif String(data.get("class", "")) == "Tank":
			sprite.modulate = Color(0.65, 0.75, 0.9)
		elif String(data.get("class", "")) == "Damage":
			sprite.modulate = Color(1.0, 0.8, 0.55)
		else:
			sprite.modulate = Color(0.6, 0.9, 0.85)


func nearest_target() -> Node2D:
	var best: Node2D = null
	var best_dist := INF
	for m in squad:
		if m == null:
			continue
		if m.has_method("is_down") and m.is_down():
			continue
		if "hp" in m and float(m.hp) <= 0.0:
			continue
		var d := position.distance_to(m.position)
		if d < best_dist:
			best_dist = d
			best = m
	return best


func _physics_process(delta: float) -> void:
	if not enabled or not alive:
		return
	touch_cooldown = maxf(0.0, touch_cooldown - delta)
	basic_timer = maxf(0.0, basic_timer - delta)
	if slow_timer > 0.0:
		slow_timer -= delta
		if slow_timer <= 0.0:
			slow_speed_mult = 1.0
			slow_damage_mult = 1.0
	if is_boss:
		add_timer -= delta
		if add_timer <= 0.0:
			add_timer = add_every_s
			boss_add_requested.emit()
	var target := nearest_target()
	if target == null:
		return
	var to_target: Vector2 = target.position - position
	var dist := to_target.length()
	if dist > 40.0:
		var desired := to_target.normalized() * speed * slow_speed_mult
		walk_velocity = Current.steer(walk_velocity,desired,Current.factors(self,desired,false),delta)
		position += walk_velocity * delta
	else:
		walk_velocity = Vector2.ZERO
	if dist <= 40.0 and touch_cooldown <= 0.0:
		if target.has_method("take_damage"):
			target.take_damage(touch_damage * slow_damage_mult)
		touch_cooldown = 1.0
	if basic_timer <= 0.0 and dist <= basic_range and dist > 40.0:
		basic_timer = basic_cooldown
		if target.has_method("take_damage"):
			target.take_damage(basic_damage * slow_damage_mult)
	position.x = clampf(position.x, arena_bounds.position.x, arena_bounds.end.x)
	position.y = clampf(position.y, arena_bounds.position.y, arena_bounds.end.y)


func take_damage(amount: float, _from_position: Vector2 = Vector2.ZERO) -> void:
	if not alive:
		return
	hp -= amount
	if hp <= 0.0:
		alive = false
		visible = false
		defeated.emit(character_id)


func push_from(from_position: Vector2, amount: float) -> void:
	if not alive:
		return
	var dir := position - from_position
	if dir.length() > 0.0:
		position += dir.normalized() * amount


func apply_slow(duration: float, speed_mult: float, damage_mult: float) -> void:
	slow_timer = duration
	slow_speed_mult = speed_mult
	slow_damage_mult = damage_mult


func reset() -> void:
	walk_velocity = Vector2.ZERO
	hp = max_hp
	alive = true
	visible = true
	basic_timer = 0.0
	touch_cooldown = 0.0
	add_timer = add_every_s
	slow_timer = 0.0
	slow_speed_mult = 1.0
	slow_damage_mult = 1.0
