extends SceneTree
## Same root mission and input paths, with a test-only adapter hookup.
## Private artwork optional. Set -- --require-art to also assert actual sheet regions.
const Visual := preload("res://scripts/animation/actor_visual.gd")
var cases := 0
var errors := 0

func _initialize() -> void:
	call_deferred("run")

func expect(ok: bool, message: String) -> void:
	cases += 1
	print(("PASS " if ok else "FAIL ") + message)
	if not ok:
		errors += 1

func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func ticks(count: int) -> void:
	for _step in range(count):
		await physics_frame

func tap(code: Key) -> void:
	key(code, true)
	await ticks(3)
	key(code, false)
	await ticks(3)

func run() -> void:
	var mission = load("res://scenes/main.tscn").instantiate()
	root.add_child(mission)
	await ticks(5)
	expect(mission.screen == "menu", "real root scene opens menu")
	await tap(KEY_ENTER)
	await tap(KEY_ENTER)
	await tap(KEY_ENTER)
	expect(mission.screen == "game", "normal keyboard entry reaches Newtown")
	if mission.screen != "game":
		quit(1)
		return
	var actor: CharacterBody2D = mission.members[mission.controlled_index]
	var legacy := actor.get_node("Sprite") as Sprite2D
	var body := Visual.new()
	actor.add_child(body)
	body.configure(&"kika", legacy)
	var requires_art := "--require-art" in OS.get_cmdline_user_args()
	expect(not requires_art or body.using_art, "real authored art imports when required")
	expect(legacy.visible != body.using_art, "art replaces legacy sprite only when available")
	expect(body.phase_player.has_animation(&"windup") and body.phase_player.has_animation(&"hit"), "native AnimationPlayer contains visual phase states")
	for fixture in [[KEY_D, Visual.Facing.EAST], [KEY_S, Visual.Facing.SOUTH], [KEY_A, Visual.Facing.WEST], [KEY_W, Visual.Facing.NORTH]]:
		var start := actor.position
		key(fixture[0], true)
		await ticks(8)
		key(fixture[0], false)
		var traveled := actor.position-start
		body.present(traveled, Vector2.ZERO, &"move")
		expect(traveled.length() > 2.0 and body.facing == fixture[1], "real input resolves to authored facing %d" % fixture[1])
		if body.using_art:
			expect(is_equal_approx(body.skin.texture.region.position.x, float(fixture[1] * 256)) and not body.skin.flip_h, "distinct atlas column with no mirroring")
	var pos := actor.position
	var hp: float = actor.hp
	var phase: StringName
	for phase_case in [[&"aim", 0], [&"windup", 0], [&"commit", 1], [&"recovery", 2]]:
		phase = phase_case[0]
		body.present(Vector2.RIGHT * 20.0, Vector2.LEFT, phase, &"CHR-002-ACT-CURRENT")
		expect(body.facing == Visual.Facing.WEST and body.visual_phase == phase, "cast phase keeps aim opposite to travel: %s" % phase)
		if body.using_art:
			expect(body.skin.texture.region.position == Vector2(648, 288*int(phase_case[1])), "Current renders the authored frame")
			expect(body.skin.offset == -Vector2(162, 267), "cast texture pins the feet")
	body.present(Vector2.ZERO, Vector2.ZERO, &"hit")
	expect(body.visual_phase == &"hit", "hit overlay accepts combat event")
	if body.using_art:
		expect(body.skin.modulate.g < 0.75, "native AnimationPlayer applies hit tint")
	body.present(Vector2.ZERO, Vector2.ZERO, &"idle")
	expect(body.facing == Visual.Facing.WEST and body.visual_phase == &"idle", "idle preserves facing after action")
	if body.using_art:
		expect(body.skin.modulate.is_equal_approx(Color.WHITE) and body.skin.offset == -Vector2(128, 267), "idle clears hit tint and shares foot anchor")
	expect(actor.position == pos and actor.hp == hp, "visuals never alter actor position or health")
	key(KEY_SPACE, true)
	await ticks(2)
	key(KEY_SPACE, false)
	expect(actor.ability_cooldown > 0.0, "existing mission signature still responds to normal input")
	body.configure(&"rig", legacy)
	expect(not body.using_art and legacy.visible and not body.skin.visible and body.skin.texture == null, "switching to a placeholder clears stale Kika art")
	body.configure(&"kika", legacy)
	body.queue_free()
	await ticks(3)
	expect(legacy.visible, "removal restores original sprite")
	print("ANIMATION_PILOT: %d/%d checks, %s" % [cases-errors, cases, "real art" if requires_art else "fallback allowed"])
	quit(0 if errors == 0 else 1)
