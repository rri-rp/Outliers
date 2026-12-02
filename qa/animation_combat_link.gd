extends SceneTree
## Cross-branch playback: input and action phases from live Newtown; no debug helper.
const Visual := preload("res://scripts/animation/actor_visual.gd")
var fails := 0
var cases := 0

func _initialize() -> void:
	call_deferred("run")

func ticks(n: int) -> void:
	for _step in range(n):
		await physics_frame

func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func tap(code: Key) -> void:
	key(code, true)
	await ticks(3)
	key(code, false)
	await ticks(3)

func check(test: bool, message: String) -> void:
	cases += 1
	fails += int(not test)
	print(("PASS " if test else "FAIL ") + message)

func run() -> void:
	var mission = load("res://scenes/main.tscn").instantiate()
	root.add_child(mission)
	await ticks(5)
	await tap(KEY_ENTER)
	await tap(KEY_ENTER)
	await tap(KEY_ENTER)
	if mission.screen != "game":
		quit(2)
		return
	var player = mission.members[mission.controlled_index]
	if not player.has_method("combat_phase"):
		print("This requires the matching combat draft.")
		quit(2)
		return
	var body
	for child in player.get_children():
		if child.get_script() == Visual:
			body = child
			break
	check(is_instance_valid(body),"the live actor owns the optional adapter at runtime, without a QA attachment")
	if not is_instance_valid(body):
		quit(1)
		return
	check(body.using_art, "private real Kika art loads in the live actor")
	var motion := InputEventMouseMotion.new()
	motion.position = player.get_global_transform_with_canvas().origin + Vector2(44,0)
	motion.global_position = motion.position
	root.push_input(motion,true)
	await ticks(4)
	key(KEY_2,true)
	await ticks(3)
	check(player.combat_phase() == &"aim" and body.visual_phase == &"aim","real hold enters gameplay preview and authored aim")
	key(KEY_2,false)
	await ticks(4)
	check(player.combat_phase() == &"windup" and body.visual_phase == &"windup","real release enters aligned windup")
	var position_before: Vector2 = player.position
	key(KEY_D,true)
	await ticks(12)
	key(KEY_D,false)
	check(player.position == position_before,"movement does not pull feet away during the cast")
	await ticks(13)
	check(player.combat_phase() == &"commit" and body.visual_phase == &"commit","real commit animates on the gameplay frame")
	check(body.visual_phase != &"commit" or body.skin.texture.region.position.y == 288,"commit selects the separate authentic release frame")
	await ticks(10)
	check(player.combat_phase() == &"recovery" and body.visual_phase == &"recovery","live recovery follows commit")
	await ticks(30)
	check(player.combat_phase() == &"idle" and body.visual_phase == &"idle","live actor returns to stable idle")
	print("COMBAT_ANIMATION: %d/%d" % [cases-fails,cases])
	quit(0 if fails == 0 else 1)
