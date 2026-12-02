extends SceneTree

const Current := preload("res://scripts/combat/current.gd")
var failures := 0
var cases := 0

func check(ok: bool, title: String) -> void:
	cases += 1
	if not ok:
		failures += 1
		push_error(title)

func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var shell = load("res://scenes/main.tscn").instantiate()
	root.add_child(shell)
	await process_frame
	for i in range(3):
		key(KEY_ENTER,true)
		key(KEY_ENTER,false)
		await physics_frame
	check(shell.screen == "game","enter from menu")
	var kika = shell.members[0]
	var cast = kika.current
	key(KEY_2,true)
	check(cast.phase == &"aim","hold previews")
	key(KEY_2,false)
	check(cast.phase == &"windup","release starts windup")
	key(KEY_ESCAPE,true)
	key(KEY_ESCAPE,false)
	check(cast.phase == &"idle" and shell.screen == "game" and cast.cooldown == 0,"free precommit cancel")
	kika.global_position = Vector2(610,620)
	var at := Vector2(650,620)
	check(kika.request_action(&"A2",at,Vector2.RIGHT,false),"legal aim")
	var preview: PackedVector2Array = cast.footprint.duplicate()
	check(is_equal_approx(preview[2].x,676),"root crate clips full width")
	kika.request_action(&"A2",at,Vector2.RIGHT)
	for i in range(26):
		cast.tick(1.0/60)
	check(cast.cooldown == 0 and cast.lifetime == 0,"no early effect")
	cast.tick(1.0/60)
	check(cast.cooldown == 12 and cast.lifetime == 6 and cast.footprint == preview,"commit uses preview")
	var member = shell.members[1]
	member.global_position = Vector2(665,620)
	check(Current.factors(member,Vector2.RIGHT,true) == Vector2(1.25,1.4),"ally with flow")
	check(Current.factors(member,Vector2.LEFT,false) == Vector2(.7,.6),"foe against flow")
	check(Current.factors(member,Vector2.UP,true) == Vector2.ONE,"perpendicular neutral")
	member.ai_controlled = true
	member.ai_enemies = []
	member.follow_target = kika
	kika.global_position = Vector2(825,620)
	member.velocity = Vector2.ZERO
	member._physics_process(1.0/60)
	check(is_equal_approx(member.velocity.x,7.0),"ally controller applies with-flow acceleration")
	var foe = shell.live_enemies[0]
	foe.squad = [member]
	foe.global_position = Vector2(670,620)
	member.global_position = Vector2(600,620)
	foe.walk_velocity = Vector2.ZERO
	foe._physics_process(1.0/60)
	check(is_equal_approx(foe.walk_velocity.x,-3.0),"enemy controller applies against-flow acceleration")
	kika.global_position = Vector2(610,620)
	member.global_position = Vector2(690,620)
	check(Current.factors(member,Vector2.RIGHT,true) == Vector2.ONE,"behind cover neutral")
	key(KEY_ESCAPE,true)
	key(KEY_ESCAPE,false)
	for i in range(4):
		await physics_frame
	check(shell.screen == "pause" and cast.cooldown == 12 and cast.lifetime == 6,"pause freezes field and cooldown")
	key(KEY_ESCAPE,true)
	key(KEY_ESCAPE,false)
	for i in range(34):
		cast.tick(1.0/60)
	check(cast.phase == &"idle" and not kika.request_action(&"A2",at,Vector2.RIGHT),"recovery and cooldown gate")
	for i in range(330):
		cast.tick(1.0/60)
	check(cast.lifetime == 0 and cast.footprint.is_empty(),"field expires")
	cast.clear()
	var crate: Node2D
	for objective in shell.objectives:
		if objective.get_script() == Current.CRATE and objective.global_position.is_equal_approx(Vector2(700,620)):
			crate = objective
			break
	if crate == null:
		push_error("Missing rebuildable cover fixture at (700,620)")
		quit(1)
		return
	crate.take_damage(crate.hp)
	kika.request_action(&"A2",at,Vector2.RIGHT)
	crate.rebuild_now()
	for i in range(27):
		cast.tick(1.0/60)
	check(cast.phase == &"idle" and cast.cooldown == 0,"changed cover invalidates locked cast")
	shell.live_enemies[0].global_position = Vector2(1000,500)
	kika.ai_controlled = true
	kika.ai_enemies = [shell.live_enemies[0]]
	kika._physics_process(1.0/60)
	check(cast.phase == &"windup","AI requests same planted cast")
	for i in range(27):
		cast.tick(1.0/60)
	shell._begin_level(2)
	kika._physics_process(1.0/60)
	check(cast.lifetime == 0 and cast.cooldown == 0,"room reset clears owned field")
	print("COMBAT_CURRENT_RESULT %d/%d" % [cases-failures,cases])
	quit(1 if failures else 0)
