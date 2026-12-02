extends SceneTree
## Capture rehearsal through InputEvents only. The RNG seed is a test fixture.
## Run with --headless --fixed-fps 60. No game debug or transition helpers.
const INPUT_STEP := 5
const FRAME_BUDGET := 60 * 150
const EXPECTED_LEVELS := [1, 2, 3]

var mission
var held := {}

func _initialize() -> void:
	call_deferred("run")

func ticks(count: int) -> void:
	for _frame in range(count):
		await physics_frame

func input_key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func tap(code: Key) -> void:
	input_key(code, true)
	await ticks(4)
	input_key(code, false)
	await ticks(4)

func apply_keys(next: Dictionary) -> void:
	for code in held:
		if not next.get(code, false):
			input_key(code, false)
	for code in next:
		if next[code] and not held.get(code, false):
			input_key(code, true)
	held = next

func fail(reason: String) -> void:
	apply_keys({})
	printerr("CAPTURE FAIL: " + reason)
	quit(1)

func nearest_living(candidates: Array, origin: Vector2) -> Node2D:
	var best: Node2D
	for candidate in candidates:
		if is_instance_valid(candidate) and candidate.alive and (best == null or candidate.position.distance_squared_to(origin) < best.position.distance_squared_to(origin)):
			best = candidate
	return best

func target_position(leader: Node2D) -> Vector2:
	if mission.events.extraction_open:
		# Lower passage bypasses the arena obstruction seen on the direct route.
		return Vector2(1220, 620) if leader.position.x < 1190.0 else Vector2(1500, 480)
	var target: Node2D
	match mission.events.level:
		1:
			target = nearest_living(mission.live_enemies, leader.position)
		2:
			target = nearest_living(mission.objectives, leader.position)
		3:
			target = mission.boss
	return target.position if is_instance_valid(target) else Vector2(1500, 480)

func run() -> void:
	mission = load("res://scenes/main.tscn").instantiate()
	root.add_child(mission)
	await ticks(4)
	if mission.screen != "menu":
		fail("the root scene did not boot to the menu")
		return
	mission.rng.seed = 2
	await tap(KEY_1) # Easy, approval-independent capture fixture.
	await tap(KEY_ENTER) # Squad select.
	if mission.screen != "select":
		fail("Enter did not open squad select")
		return
	await tap(KEY_ENTER) # Default squad, briefing.
	if mission.screen != "briefing" or mission.squad_ids != ["kika", "tensile", "rig"] or mission.boss_id != "fuse":
		fail("capture fixture did not produce Kika/Tensile/Rig versus Fuse")
		return

	var levels: Array[int] = []
	var briefings: Array[int] = []
	var saw_extraction := false
	var saw_boss_alive := false
	for _frame in range(0, FRAME_BUDGET, INPUT_STEP):
		await ticks(INPUT_STEP)
		if mission.screen == "results":
			apply_keys({})
			var pass_route: bool = mission.game_won and levels == EXPECTED_LEVELS and briefings == EXPECTED_LEVELS and saw_boss_alive and saw_extraction and mission.events.defeats >= 10 and mission.objectives_broken == 3
			if not pass_route:
				fail("run did not complete all gates: %s / %s / %s" % [levels, briefings, mission.results_label.text])
				return
			print(mission.results_label.text)
			await tap(KEY_ENTER)
			if mission.screen != "menu":
				fail("Enter did not return to the menu after the debrief")
				return
			print("CAPTURE PASS: all three briefings, elimination, three conduits, live Fuse, extraction, debrief, return to menu")
			quit(0)
			return
		if mission.screen == "briefing":
			apply_keys({})
			briefings.append(mission.events.level)
			await tap(KEY_ENTER)
			continue
		if mission.screen != "game":
			continue
		if not mission.events.level in levels:
			levels.append(mission.events.level)
			print("CAPTURE LEVEL %d at %.2fs" % [mission.events.level, mission.elapsed])
		if mission.events.level == 3 and is_instance_valid(mission.boss) and mission.boss.alive:
			saw_boss_alive = true
		var extracting: bool = mission.events.extraction_open
		saw_extraction = saw_extraction or extracting
		var leader: Node2D = mission.members[mission.controlled_index]
		var to := target_position(leader) - leader.position
		var basic_range := float(leader.data.get("basic", {}).get("range_px", 100))
		var range_limit := 20.0 if extracting else maxf(28.0, basic_range * 0.68)
		var move := to if to.length() > range_limit else Vector2.ZERO
		apply_keys({
			KEY_W: move.y < -12, KEY_S: move.y > 12,
			KEY_A: move.x < -12, KEY_D: move.x > 12,
			KEY_J: not extracting, KEY_SPACE: not extracting, KEY_SHIFT: extracting,
		})
	fail("frame budget expired at level %d (defeats %d, conduits %d)" % [mission.events.level, mission.events.defeats, mission.objectives_broken])
