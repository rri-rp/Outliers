extends CharacterBody2D
# Playable squad member: Kika, Tensile, or any roster fighter.
# Numbers come from data/*.json (or the roster training kit), NOT from art.
# Movement is screen-space with a 0.5 y-scale to match the diamond
# isometric tiles. This is the slice's isometric-feel movement, not a
# strict isometric grid.
#
# Two control modes:
#   human (ai_controlled=false): WASD/arrows, Shift dash, J basic,
#     Space signature. This is the squad member the Director drives.
#   ai (ai_controlled=true): follows the controlled member, engages the
#     nearest enemy in range, uses its signature on cooldown. This is
#     how the two allies fight beside the player.
#
# Sprite: Kika uses the real pilot atlas when res://assets/kika_atlas.png
# is present (front/rear rows; sides are a mirrored stopgap until SP-06
# delivers true 4-direction art). Everyone else uses the procedural
# frames from the slice. Missing art never crashes the run — the loader
# falls back silently.

signal attack_pressed
signal ability_pressed
signal dash_used

const ATLAS_PATH := "res://assets/kika_atlas.png"
const ATLAS_CELL := Vector2i(192, 256)
const ATLAS_PIVOT := Vector2(96, 240)
const ATLAS_DISPLAY_PX := 96.0
const ATLAS_ART_PX := 220.0

var character_id: String = "kika"
var data: Dictionary = {}
var hp: float = 100.0
var hp_max: float = 100.0
var energy: float = 100.0
var energy_max: float = 100.0
var energy_regen: float = 12.0
var speed: float = 180.0
var facing: String = "down"
var enabled: bool = true
var moving: bool = false
var ai_controlled: bool = false
var follow_target: Node2D = null
var ai_enemies: Array = []
var arena_bounds: Rect2 = Rect2(180, 140, 920, 480)
var dash_timer: float = 0.0
var dash_cooldown: float = 0.0
var attack_timer: float = 0.0
var attack_cooldown: float = 0.0
var ability_cooldown: float = 0.0
var harden_timer: float = 0.0
var anim_time: float = 0.0
var textures: Dictionary = {}
var using_atlas: bool = false

@onready var sprite: Sprite2D = $Sprite


func _ready() -> void:
	load_character(character_id)


func is_down() -> bool:
	return hp <= 0.0


func load_character(new_id: String) -> void:
	character_id = new_id
	var text := FileAccess.get_file_as_string("res://data/" + new_id + ".json")
	if text.is_empty():
		# No per-character file: fall back to the roster training kit.
		var roster := OutliersRoster.new()
		if roster.load_roster():
			data = roster.kit_for(new_id)
		else:
			data = {}
	else:
		var parsed: Variant = JSON.parse_string(text)
		data = parsed if parsed is Dictionary else {}
	hp = float(data.get("hp", 100))
	hp_max = hp
	energy_max = float(data.get("energy_max", 100))
	energy = energy_max
	energy_regen = float(data.get("energy_regen_per_sec", 12))
	speed = float(data.get("speed", 180))
	dash_timer = 0.0
	dash_cooldown = 0.0
	attack_timer = 0.0
	attack_cooldown = 0.0
	ability_cooldown = 0.0
	harden_timer = 0.0
	facing = "down"
	_load_textures()


func _load_textures() -> void:
	textures = {}
	using_atlas = false
	if character_id == "kika" and ResourceLoader.exists(ATLAS_PATH):
		var sheet: Texture2D = load(ATLAS_PATH)
		if sheet != null:
			using_atlas = true
			textures["idle"] = _atlas_frames(sheet, 0, [0, 1])
			textures["walk_down"] = _atlas_frames(sheet, 0, [2, 3, 4, 5, 6, 7])
			textures["walk_up"] = _atlas_frames(sheet, 1, [2, 3, 4, 5, 6, 7])
			# Stopgap: no side row in the pilot atlas. Sides mirror the
			# front walk until SP-06 delivers true 4-direction art.
			textures["walk_side"] = textures["walk_down"]
			textures["attack"] = _atlas_frames(sheet, 0, [0, 1])
			sprite.centered = false
			sprite.offset = -ATLAS_PIVOT
			sprite.position = Vector2.ZERO
			sprite.scale = Vector2.ONE * (ATLAS_DISPLAY_PX / ATLAS_ART_PX)
			return
	for key in ["idle", "walk_down", "walk_up", "walk_side", "attack"]:
		var frames: Array = []
		for i in range(2):
			var path := "res://assets/sprites/%s/%s_%d.png" % [character_id, key, i]
			if ResourceLoader.exists(path):
				frames.append(load(path))
		textures[key] = frames
	var dash_path := "res://assets/sprites/%s/dash_0.png" % character_id
	if ResourceLoader.exists(dash_path):
		textures["dash"] = [load(dash_path)]
	# No art files on disk (branch before the Drive art lands): every
	# empty animation gets a generated placeholder so the run still reads.
	for key in textures:
		if (textures[key] as Array).is_empty():
			textures[key] = [_placeholder_texture()]
	sprite.centered = true
	sprite.offset = Vector2.ZERO
	sprite.position = Vector2(0, -48)
	sprite.scale = Vector2(1.25, 1.25)


func _placeholder_color() -> Color:
	match character_id:
		"kika":
			return Color(0.35, 0.75, 0.75)
		"tensile":
			return Color(0.9, 0.55, 0.35)
	var h := float(abs(character_id.hash()) % 360) / 360.0
	return Color.from_hsv(h, 0.55, 0.85)


func _placeholder_texture() -> Texture2D:
	var base := _placeholder_color()
	var img := Image.create(64, 96, false, Image.FORMAT_RGBA8)
	img.fill(base)
	var dark := base.darkened(0.4)
	for x in range(64):
		for y in [0, 1, 94, 95]:
			img.set_pixel(x, y, dark)
	for x in [0, 1, 62, 63]:
		for y in range(96):
			img.set_pixel(x, y, dark)
	return ImageTexture.create_from_image(img)


func _atlas_frames(sheet: Texture2D, row: int, cols: Array) -> Array:
	var frames: Array = []
	for col in cols:
		var tile := AtlasTexture.new()
		tile.atlas = sheet
		tile.region = Rect2(Vector2(int(col) * ATLAS_CELL.x, row * ATLAS_CELL.y), Vector2(ATLAS_CELL))
		tile.filter_clip = true
		frames.append(tile)
	return frames


func nearest_enemy() -> Node2D:
	var best: Node2D = null
	var best_dist := INF
	for e in ai_enemies:
		if not is_instance_valid(e):
			continue
		if "alive" in e and not bool(e.alive):
			continue
		var d := position.distance_to(e.position)
		if d < best_dist:
			best_dist = d
			best = e
	return best


func _ai_input(_delta: float) -> Vector2:
	var dir := Vector2.ZERO
	var foe := nearest_enemy()
	if foe != null:
		var basic: Dictionary = data.get("basic", {})
		var range_px := float(basic.get("range_px", 100))
		var d := position.distance_to(foe.position)
		if d > range_px * 0.8:
			dir = (foe.position - position).normalized()
	elif follow_target != null and follow_target != self:
		var d := position.distance_to(follow_target.position)
		if d > 130.0:
			dir = (follow_target.position - position).normalized()
	if dir != Vector2.ZERO:
		dir = dir.normalized()
	return dir


func _physics_process(delta: float) -> void:
	if not enabled:
		velocity = Vector2.ZERO
		move_and_slide()
		return
	dash_cooldown = maxf(0.0, dash_cooldown - delta)
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	ability_cooldown = maxf(0.0, ability_cooldown - delta)
	attack_timer = maxf(0.0, attack_timer - delta)
	if harden_timer > 0.0:
		harden_timer = maxf(0.0, harden_timer - delta)
	energy = minf(energy_max, energy + energy_regen * delta)

	var input_dir := Vector2.ZERO
	var want_dash := false
	var want_attack := false
	var want_ability := false
	if ai_controlled:
		input_dir = _ai_input(delta)
		var foe := nearest_enemy()
		if foe != null:
			var basic: Dictionary = data.get("basic", {})
			var range_px := float(basic.get("range_px", 100))
			if position.distance_to(foe.position) <= range_px:
				want_attack = true
			var sig: Dictionary = data.get("signature", {})
			if position.distance_to(foe.position) <= float(sig.get("range_px", 0)):
				want_ability = true
	else:
		input_dir = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		want_dash = Input.is_action_pressed("dash")
		want_attack = Input.is_action_pressed("attack")
		want_ability = Input.is_action_pressed("ability")
	moving = input_dir != Vector2.ZERO
	if moving:
		input_dir = input_dir.normalized()
		if absf(input_dir.x) >= absf(input_dir.y):
			facing = "left" if input_dir.x < 0.0 else "right"
		else:
			facing = "up" if input_dir.y < 0.0 else "down"

	# Isometric-feel velocity: full x speed, half y speed.
	var vel := Vector2(input_dir.x * speed, input_dir.y * speed * 0.5)
	if want_dash and dash_cooldown <= 0.0 and moving:
		dash_timer = 0.25
		dash_cooldown = 2.0
		dash_used.emit()
	if dash_timer > 0.0:
		dash_timer = maxf(0.0, dash_timer - delta)
		vel *= 2.2
	if harden_timer > 0.0:
		vel *= 0.7
	velocity = vel
	move_and_slide()
	position.x = clampf(position.x, arena_bounds.position.x, arena_bounds.end.x)
	position.y = clampf(position.y, arena_bounds.position.y, arena_bounds.end.y)

	var basic: Dictionary = data.get("basic", {})
	if want_attack and attack_cooldown <= 0.0 and energy >= float(basic.get("energy_cost", 10)):
		attack_timer = 0.3
		attack_cooldown = float(basic.get("cooldown_s", 1.0))
		energy -= float(basic.get("energy_cost", 10))
		attack_pressed.emit()

	var signature: Dictionary = data.get("signature", {})
	if want_ability and ability_cooldown <= 0.0 and energy >= float(signature.get("energy_cost", 30)):
		ability_cooldown = float(signature.get("cooldown_s", 10))
		energy -= float(signature.get("energy_cost", 30))
		if String(signature.get("id", "")) == "harden":
			harden_timer = float(signature.get("duration_s", 4))
		ability_pressed.emit()

	anim_time += delta
	_update_sprite()


func _update_sprite() -> void:
	var anim := "idle"
	if dash_timer > 0.0:
		anim = "dash"
	elif attack_timer > 0.0:
		anim = "attack"
	elif moving:
		if facing == "left" or facing == "right":
			anim = "walk_side"
		elif facing == "up":
			anim = "walk_up"
		else:
			anim = "walk_down"
	var frames: Array = textures.get(anim, [])
	if frames.is_empty():
		return
	var fps := 6.0 if anim.begins_with("walk") else 4.0 if anim == "attack" else 2.0
	var idx := int(anim_time * fps) % frames.size()
	sprite.texture = frames[idx]
	sprite.flip_h = facing == "left"


func take_damage(amount: float) -> void:
	var mult := 0.5 if harden_timer > 0.0 else 1.0
	hp = maxf(0.0, hp - amount * mult)


func get_damage_multiplier() -> float:
	return 0.5 if harden_timer > 0.0 else 1.0
