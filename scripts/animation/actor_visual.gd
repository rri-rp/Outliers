extends Node2D
## Render-only. Combat supplies phase transitions and locked aim; animation never
## advances a cast, chooses a target, or changes the actor's collision or motion.
const WALK_PATH := "res://assets/animation/kika/kika_action_v2.png"
const CAST_PATH := "res://assets/animation/kika/kika_current_pilot.png"
const WALK_CELL := Vector2i(256, 288)
const CAST_CELL := Vector2i(324, 288)
const DISPLAY_SCALE := 0.39
const PIVOT_Y := 267
const MOVEMENT_EPSILON_SQ := 4.0
const WALK_DISTANCE_PER_POSE := 17.0
const CURRENT_IDS := [&"current", &"CHR-002-ACT-CURRENT"]
const PHASES := [&"idle", &"move", &"aim", &"windup", &"commit", &"recovery", &"hit"]

# Authored sheet order: east, south, west, north. Never mirror a sprite.
enum Facing { EAST, SOUTH, WEST, NORTH }
var facing: Facing = Facing.SOUTH
var visual_phase: StringName = &"idle"
var active_action: StringName = &""
var using_art := false
var phase_player: AnimationPlayer
var skin: Sprite2D
var _legacy: CanvasItem
var _legacy_was_visible := false
var _last_position := Vector2.ZERO
var _distance := 0.0
var _last_mode: StringName = &""
var _walk: Texture2D
var _cast: Texture2D
var _walk_frames: Array[AtlasTexture] = []
var _cast_frames: Array[AtlasTexture] = []

func _ready() -> void:
	# Track effects live on the visual child, while the art's feet share the parent origin.
	skin = Sprite2D.new()
	skin.name = "Skin"
	skin.centered = false
	skin.scale = Vector2.ONE * DISPLAY_SCALE
	add_child(skin)
	phase_player = AnimationPlayer.new()
	phase_player.name = "PhasePlayer"
	add_child(phase_player)
	var library := AnimationLibrary.new()
	for key: StringName in PHASES:
		var clip := Animation.new()
		var states := [Color.WHITE, Vector2.ONE]
		match key:
			&"windup": states = [Color(0.89, 1.0, 1.0), Vector2(0.94, 0.98)]
			&"commit": states = [Color(1.09, 1.16, 1.12), Vector2(1.035, 1.025)]
			&"hit": states = [Color(1.0, 0.62, 0.62), Vector2(0.95, 0.985)]
		var tint := clip.add_track(Animation.TYPE_VALUE)
		clip.track_set_path(tint, NodePath("Skin:modulate"))
		clip.track_insert_key(tint, 0.0, states[0])
		var resize := clip.add_track(Animation.TYPE_VALUE)
		clip.track_set_path(resize, NodePath("Skin:scale"))
		clip.track_insert_key(resize, 0.0, states[1] * DISPLAY_SCALE)
		library.add_animation(key, clip)
	phase_player.add_animation_library(&"", library)
	_last_position = global_position

func configure(actor_id: StringName, legacy: CanvasItem = null) -> void:
	# Optional files; absent, malformed, or partially installed art never hides fallback.
	restore_legacy()
	_legacy = legacy
	_legacy_was_visible = is_instance_valid(_legacy) and _legacy.visible
	_walk = _load_sheet(WALK_PATH, WALK_CELL * Vector2i(4, 5)) if actor_id == &"kika" else null
	_cast = _load_sheet(CAST_PATH, CAST_CELL * Vector2i(4, 3)) if _walk != null else null
	using_art = _walk != null
	skin.visible = using_art
	if not using_art:
		skin.texture = null
	_walk_frames = _make_frames(_walk, WALK_CELL, 5)
	_cast_frames = _make_frames(_cast, CAST_CELL, 3)
	facing = Facing.SOUTH
	_distance = 0.0
	_last_position = global_position
	_last_mode = &""
	if using_art and is_instance_valid(_legacy):
		_legacy.hide()
	present(Vector2.ZERO, Vector2.ZERO, &"idle")

func restore_legacy() -> void:
	if is_instance_valid(_legacy):
		_legacy.visible = _legacy_was_visible

func _exit_tree() -> void:
	restore_legacy()

func _load_sheet(path: String, size: Vector2i) -> Texture2D:
	if not ResourceLoader.exists(path, "Texture2D"):
		return null
	var sheet := ResourceLoader.load(path, "Texture2D") as Texture2D
	return sheet if sheet != null and sheet.get_size().is_equal_approx(Vector2(size)) else null

func _make_frames(sheet: Texture2D, cell: Vector2i, rows: int) -> Array[AtlasTexture]:
	var frames: Array[AtlasTexture] = []
	if sheet != null:
		for row in range(rows):
			for column in range(4):
				var tile := AtlasTexture.new()
				tile.atlas = sheet
				tile.region = Rect2(Vector2(Vector2i(column, row) * cell), Vector2(cell))
				tile.filter_clip = true
				frames.append(tile)
	return frames

static func direction_of(vector: Vector2) -> Facing:
	if absf(vector.x) >= absf(vector.y):
		return Facing.EAST if vector.x >= 0 else Facing.WEST
	return Facing.SOUTH if vector.y >= 0 else Facing.NORTH

func present(motion: Vector2, aim: Vector2, phase: StringName, action: StringName = &"") -> void:
	var step := global_position.distance_to(_last_position)
	_last_position = global_position
	var locomotion := motion.length_squared() > MOVEMENT_EPSILON_SQ
	var is_cast := phase in [&"aim", &"windup", &"commit", &"recovery"]
	visual_phase = phase if is_cast or phase == &"hit" else (&"move" if locomotion else &"idle")
	active_action = action
	if is_cast and aim.length_squared() > MOVEMENT_EPSILON_SQ * 0.0001:
		facing = direction_of(aim)
	elif locomotion and not is_cast:
		facing = direction_of(motion)
	if step <= 50.0 and locomotion and not is_cast:
		_distance += step
	elif not locomotion:
		_distance = 0.0
	if not using_art:
		return
	var use_cast := is_cast and action in CURRENT_IDS and not _cast_frames.is_empty()
	var cell := CAST_CELL if use_cast else WALK_CELL
	var row := 0
	if use_cast:
		row = 1 if phase == &"commit" else (2 if phase == &"recovery" else 0)
	elif is_cast:
		# Neutral bodies may use the generic action pose, but never another action's authored release.
		row = 4 if phase in [&"commit", &"recovery"] else 0
	elif locomotion:
		row = 1 + posmod(int(_distance / WALK_DISTANCE_PER_POSE), 2)
	skin.texture = (_cast_frames if use_cast else _walk_frames)[row * 4 + facing]
	skin.offset = -Vector2(cell.x / 2.0, PIVOT_Y)
	if _last_mode != visual_phase:
		_last_mode = visual_phase
		phase_player.play(visual_phase)
		phase_player.advance(0.0)
