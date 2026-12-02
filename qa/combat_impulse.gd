extends SceneTree

var failures := 0
var cases := 0
var kika
var foe
var ally
const DT := 1.0/60.0

func check(ok: bool, title: String) -> void:
	cases += 1
	if not ok:
		failures += 1
		push_error(title)

func key(code: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func step(count: int) -> void:
	for i in range(count):
		kika.impulse.tick(DT)

func cast() -> void:
	kika.impulse.clear()
	kika.request_action(&"basic",Vector2.ZERO,Vector2.RIGHT)
	step(36)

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
	kika = shell.members[0]
	ally = shell.members[1]
	foe = shell.live_enemies[0]
	kika.global_position = Vector2(400,400)
	foe.global_position = Vector2(450,400)
	ally.global_position = Vector2(425,400)
	var hp: float = foe.hp
	key(KEY_J,true)
	kika._physics_process(DT)
	key(KEY_J,false)
	check(kika.combat_action() == &"CHR-002-ACT-IMPULSE" and kika.combat_phase() == &"windup","J starts directional Basic")
	step(5)
	check(kika.impulse.flight == 0 and foe.hp == hp,"no early launch")
	step(1)
	check(kika.combat_phase() == &"commit" and kika.impulse.flight == 80,"launch at tick six")
	check(not kika.request_action(&"A2",kika.position,Vector2.RIGHT),"cast excludes Current")
	step(6)
	check(kika.combat_phase() == &"recovery" and foe.hp == hp,"projectile travels before impact")
	step(24)
	check(foe.hp == hp-6 and foe.global_position == Vector2(462,400),"declining ally ignored, first foe hit and pushed")
	check(kika.combat_phase() == &"idle","full cycle ends on tick 36")
	hp = foe.hp
	ally.assist_opt_in = true
	var ally_hp: float = ally.hp
	cast()
	check(ally.hp == ally_hp and ally.assist_lock == 1.5 and foe.hp == hp,"consenting ally consumes shot without damage")
	ally.ai_enemies = []
	ally.follow_target = null
	for i in range(12):
		ally._physics_process(DT)
	check(ally.global_position.is_equal_approx(Vector2(440,400)),"assist travels 1.5 meters at 8 meters/s")
	cast()
	check(foe.hp == hp-6 and ally.assist_distance == 0,"assist lockout prevents repeat nudge")
	ally.take_damage(1)
	check(ally.hp == ally_hp-1 and ally.combat_phase() == &"hit","lockout permits damage and reports hit presentation")
	kika.request_action(&"basic",Vector2.ZERO,Vector2.RIGHT,true,true)
	step(6)
	check(kika.impulse.flight == 0 and kika.assist_distance == 15,"self modifier grants same assist")
	step(30)
	check(not kika.request_action(&"basic",Vector2.ZERO,Vector2.RIGHT,true,true),"self lockout rejects")
	kika.global_position = Vector2(640,620)
	foe.global_position = Vector2(716,620)
	hp = foe.hp
	cast()
	check(foe.hp == hp,"crate blocks projectile")
	foe.global_position = Vector2(670,620)
	cast()
	check(foe.hp == hp-6 and is_equal_approx(foe.position.x,672),"push clips against cover")
	kika.global_position = Vector2(400,400)
	foe.global_position = Vector2(490,400)
	hp = foe.hp
	cast()
	check(foe.hp == hp and kika.impulse.flight == 0,"range expiry")
	kika.request_action(&"basic",Vector2.ZERO,Vector2.RIGHT)
	key(KEY_ESCAPE,true)
	key(KEY_ESCAPE,false)
	step(36)
	check(kika.impulse.phase == &"idle" and foe.hp == hp and shell.screen == "game","cancel before commit")
	kika.ai_controlled = true
	kika.ai_enemies = [foe]
	foe.global_position = Vector2(430,400)
	kika._physics_process(DT)
	check(kika.combat_action() == &"CHR-002-ACT-IMPULSE","AI uses same action")
	step(6)
	kika.take_damage(100000)
	check(kika.impulse.flight == 0,"owner defeat clears projectile")
	print("COMBAT_IMPULSE_RESULT %d/%d" % [cases-failures,cases])
	quit(1 if failures else 0)
