extends SceneTree
## Deterministic in-engine integration checks, not a windowed playtest.
var ok := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(value: bool, label: String) -> void:
	if value:
		ok += 1
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func key(scene: Node, code: Key, pressed: bool = true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	scene._unhandled_input(event)

func run() -> void:
	var scene = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	scene.boss_rng.seed = 531
	check(scene.state == "select" and scene.room.id == "entry", "real entry point opens selection")
	key(scene,KEY_RIGHT)
	key(scene,KEY_3)
	check(scene.difficulty == 2 and scene.selected == "Tensile", "selection and difficulty accept keyboard")
	key(scene,KEY_ENTER)
	check(scene.state == "brief" and scene.health == 4 and "training" in scene.transition_copy, "selection feeds authored training brief and difficulty")
	key(scene,KEY_ENTER)
	check(scene.state == "active" and scene.squad.party[0] == "Tensile" and scene.squad.party.size() == 3 and scene.squad.reserve.size() == 6, "one lead two allies six reserves")
	check(scene.squad.active.size() == 5 and not scene.squad.add("Grit"), "active cap prevents sixth combatant")
	check(not scene.squad.add("Tensile"), "active identity cannot duplicate")
	key(scene,KEY_Q)
	check(scene.immune >= 1.0 and scene.bonus_pulses == 0, "Tensile braces instead of empowering shots")
	scene.state = "select"
	key(scene,KEY_2)
	key(scene,KEY_LEFT)
	key(scene,KEY_ENTER)
	key(scene,KEY_E)
	key(scene,KEY_Q)
	check(scene.bonus_pulses == 2 and scene.health == 5, "Rig empowers shots on standard difficulty")
	check(scene.defeat_target == 10, "Standard checkpoint defaults to ten defeats")
	scene.strike()
	check(scene.bonus_pulses == 1, "empowered pulse consumed only once")
	scene.selected = "Kika"
	scene.boss_name = "Fuse"
	scene.rooms[0]["defeat_target"] = 2
	scene.load_room(0)
	check(root.content_scale_size == Vector2i(1280,720) and root.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_KEEP, "16:9 canvas; keep aspect")
	check(scene.valid_cast(), "default player, ally, boss unique")
	var original: Dictionary = scene.cast.duplicate()
	scene.cast.ally = "kIkA "
	check(not scene.valid_cast(), "player identity duplication rejected")
	scene.cast.ally = "Protocol Support"
	scene.cast.boss = "Protocol Siege"
	check(not scene.valid_cast(), "two Protocol frames count as one identity")
	scene.cast = original
	var base: Vector2 = scene.player
	scene.step_player(Vector2.RIGHT, 0.1)
	check(is_equal_approx(scene.player.distance_to(base),22.2), "movement integrates at correct speed")
	scene.player = Vector2(110,273)
	scene.step_player(Vector2.UP,0.2)
	check(is_equal_approx(scene.player.y,272), "walk floor clamps north pivot")
	check(scene.player.y - 220 * 0.48 >= scene.BOARD.position.y, "north reserve contains Kika art at maximum frame height")
	check(scene.floor_area.size.x > scene.PLAY_FLOOR.size.x and scene.exit_world.x > scene.BOARD.end.x, "entry extends beyond the fixed viewport")
	scene.player = scene.exit_world
	scene.update_camera()
	check(scene.camera_offset.x > 0 and scene.BOARD.has_point(scene.exit_world-scene.camera_offset), "camera reveals the expanded exit")
	scene.load_room(0)
	check(scene.camera_offset == Vector2.ZERO,"retry resets camera")
	var atlas = scene.kika_atlas
	if ResourceLoader.exists(scene.KIKA_ART_PATH, "Texture2D"):
		check(atlas != null and atlas.get_size() == Vector2(1024,1440), "four-by-five action atlas imports")
	else:
		check(atlas == null, "code-only checkout uses schematic fallback")
	var actor_motion = scene.motion
	for direction in [Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP]:
		actor_motion.reset()
		actor_motion.advance(direction*20,0.10)
		var expected := [Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP].find(direction)
		check(actor_motion.frame().x == expected,"movement faces correct authored direction %d" % expected)
	actor_motion.trigger(3,Vector2.UP,0.20)
	actor_motion.advance(Vector2.RIGHT*10,0.10)
	check(actor_motion.frame() == Vector2i(3,3),"attack faces aim rather than travel while its pose is active")
	actor_motion.advance(Vector2.RIGHT*10,0.11)
	check(actor_motion.frame().x == 0,"movement reclaims facing on recovery")
	actor_motion.trigger(4,Vector2.LEFT,0.18)
	check(actor_motion.frame() == Vector2i(2,4),"Current has its own cast pose and direction")
	var nav_path := Vector2(580,402)
	for i in range(100):
		nav_path = scene.steer(nav_path,Vector2(775,402),160,1.0/30)
	check(nav_path.distance_to(Vector2(775,402)) < 25, "navigation detours around a solid blocker")
	var scout: Dictionary = scene.sentries[0]
	var before_scout: Vector2 = scout.position
	scene.player = before_scout+Vector2(-240,90)
	scene.tick_rival(scout,0.1,0.08)
	check(scout.position != before_scout,"rival closes distance instead of remaining a static zone")
	scene.player = scout.position+Vector2(-60,12)
	scout.timer = 0
	scene.tick_rival(scout,0.1,0.08)
	check(scout.ready and scout.lock == scene.player,"rival telegraphs a locked point before damage")
	scene.load_room(0)
	check(scene.walk(Vector2(595,403),Vector2(24,0),12) == Vector2(595,403), "solid cover blocks actor")
	check(not scene.line_clear(Vector2(600,403),Vector2(745,403)), "solid cover breaks line")
	scene.player = scene.exit_world
	key(scene,KEY_E)
	check(scene.index == 0, "exit locks until clear")
	for s in scene.sentries:
		scene.player = s.position - Vector2(80,0)
		scene.aim = Vector2.RIGHT
		for hit in range(3):
			scene.attack_cd = 0.0
			key(scene,KEY_SPACE)
	check(scene.unlocked, "combat opens entry door")
	scene.player = scene.exit_world
	key(scene,KEY_E)
	check(scene.index == 1 and not scene.unlocked and scene.state == "brief", "door enters second room and displays transition")
	key(scene,KEY_ENTER)
	var blocked_at := Vector2(585,447)
	scene.player = blocked_at
	scene.aim = Vector2.RIGHT
	check(not scene.line_clear(blocked_at,Vector2(750,447)), "breakable blocks line before impact")
	for hit in range(2):
		scene.attack_cd = 0
		scene.strike()
	check(scene.props[0].hp == 0 and scene.line_clear(blocked_at,Vector2(750,447)), "attacking breakable opens a new lane")
	var rival: Dictionary = scene.sentries[0]
	var downed: String = rival.id
	scene.damage_rival(rival, 9)
	check(not scene.squad.add(downed) and scene.squad.active.size() == 4, "defeat vacates slot but same identity cannot respawn immediately")
	scene.player = scene.START
	scene._physics_process(1.0)
	check(rival.hp == 0, "downed rival absent during cooldown")
	scene._physics_process(5.1)
	check(rival.hp == 3 and rival.id != downed and scene.squad.active.size() == 5, "relay replaces rival with a distinct reserve after timer")
	for i in range(3):
		scene.hurt_ally(0)
	check(scene.ally_hp[0] == 0 and not scene.squad.add(scene.squad.party[1]), "downed ally cannot rejoin before delay")
	scene.player = Vector2(500,580)
	scene._physics_process(6.1)
	check(scene.ally_hp[0] > 0 and scene.squad.active.has(String(scene.squad.party[1]).to_lower()), "downed ally returns in-bounds after delay")
	scene.player = scene.socket
	key(scene,KEY_E)
	check(not scene.unlocked, "socket cannot advance without relay")
	scene.player = scene.core
	key(scene,KEY_E)
	check(scene.carrying, "interact picks up relay")
	base = scene.player
	scene.step_player(Vector2.RIGHT,0.1)
	check(is_equal_approx(scene.player.distance_to(base),16.4), "delivery changes traversal")
	scene.player = scene.socket
	key(scene,KEY_E)
	check(scene.unlocked and not scene.carrying, "interact delivers relay")
	key(scene,KEY_R)
	check(scene.index == 1 and not scene.unlocked and not scene.carrying, "room retry restores objective")
	scene.player = scene.core
	key(scene,KEY_E)
	scene.player = scene.socket
	key(scene,KEY_E)
	scene.player = scene.exit_world
	key(scene,KEY_E)
	check(scene.index == 2 and scene.boss_hp == 8 and scene.state == "brief", "delivery advances to Apex briefing")
	key(scene,KEY_E)
	check(scene.squad.active.size() == 4, "boss room has party plus one distinct Apex")
	scene.player = scene.boss - Vector2(175,0)
	scene.aim = Vector2.RIGHT
	scene.strike()
	check(scene.boss_hp == 8, "boss only vulnerable during recovery")
	scene.tick_boss(1.32)
	check(scene.phase == "warning" and scene.target == scene.player, "boss commits to visible warning position")
	scene.player.y += 120
	scene.tick_boss(0.84)
	check(scene.phase == "impact" and scene.health == 5, "leaving warning avoids impact")
	scene.tick_boss(0.25)
	check(scene.phase == "recovery", "impact opens punish window")
	scene.player = scene.boss - Vector2(160,0)
	for cycle in range(3):
		if cycle != 0:
			scene.tick_boss(1.56)
			scene.tick_boss(1.16)
			scene.player.y += 118
			scene.tick_boss(0.84)
			scene.tick_boss(0.25)
			scene.player = scene.boss - Vector2(160,0)
		for hit in range(3):
			scene.attack_cd = 0.0
			scene.strike()
	check(scene.boss_hp == 0 and scene.unlocked, "repeatable windows defeat boss and open door")
	scene.player = scene.exit_world
	key(scene,KEY_E)
	check(scene.state == "complete", "extraction completes playable route")
	key(scene,KEY_R)
	check(scene.state == "select", "completion returns to selection")
	key(scene,KEY_ENTER)
	key(scene,KEY_ENTER)
	check(scene.index == 0 and scene.health == 5 and scene.state == "active", "replay resets run")
	scene.aim = Vector2.RIGHT
	scene.player = Vector2(320,385)
	scene.current_hover = Vector2(350,385)
	scene.blockers.clear()
	scene.props.clear()
	scene.refresh_nav()
	key(scene,KEY_2)
	check(scene.current.aiming and scene.support_cd == 0, "hold Current previews with no cooldown or effect")
	key(scene,KEY_ESCAPE)
	key(scene,KEY_2,false)
	check(not scene.current.aiming and scene.support_cd == 0, "cancel then release does not spend Current")
	key(scene,KEY_2)
	key(scene,KEY_2,false)
	check(scene.current.pending() and scene.current.duration == 0 and scene.support_cd == 0, "release starts windup, not cooldown")
	var planted: Vector2 = scene.current.origin
	check(planted == Vector2(350,385), "ground point sets the lane origin rather than caster")
	scene.step_player(Vector2.RIGHT,1.0/60)
	check(scene.player == Vector2(320,385), "ground placement plants Kika during startup")
	key(scene,KEY_ESCAPE)
	check(not scene.current.pending() and scene.support_cd == 0,"escape cancels a precommit windup without spending")
	key(scene,KEY_2)
	key(scene,KEY_2,false)
	for i in range(26):
		scene._physics_process(1.0/60)
	check(scene.current.duration == 0 and scene.support_cd == 0, "no early commit on tick 26")
	scene._physics_process(1.0/60)
	check(scene.current.pose_row() == 1 and is_equal_approx(scene.support_cd,12), "tick 27 commits Current and starts cooldown")
	var before: Vector2 = scene.player
	scene.step_player(Vector2.RIGHT,1.0/60)
	check(scene.player == before,"release pose is still planted")
	for i in range(6):
		scene._physics_process(1.0/60)
	check(scene.current.pose_row() == 2,"separate follow-through begins after .55 seconds")
	for i in range(27):
		scene._physics_process(1.0/60)
	check(scene.current.pose_row() == -1,"cast ends at one second while lane persists")
	if ResourceLoader.exists(scene.CURRENT_ART_PATH,"Texture2D"):
		check(scene.current_atlas != null and scene.current_atlas.get_size() == Vector2(1296,864),"four directions and three authored Current phases import")
	else:
		check(scene.current_atlas == null, "code-only Current uses optional art fallback")
	var inside := planted+Vector2(45,0)
	check(scene.current.factors(inside,Vector2.RIGHT,true).is_equal_approx(Vector2(1.25,1.40)), "with-flow ally receives speed and acceleration boost")
	check(scene.current.factors(inside,Vector2.LEFT,false).is_equal_approx(Vector2(0.70,0.60)), "against-flow rival receives speed and acceleration penalty")
	check(scene.current.factors(inside,Vector2.UP,true) == Vector2.ONE and scene.current.factors(inside+Vector2(0,48),Vector2.RIGHT,true) == Vector2.ONE, "crossing and outside-lane movement unchanged")
	check(scene.current.factors(inside,Vector2.ZERO,true) == Vector2.ONE and scene.current.factors(inside,Vector2.LEFT,true) == Vector2.ONE and scene.current.factors(inside,Vector2.RIGHT,false) == Vector2.ONE, "idle and opposite team/direction pairings are neutral")
	scene.player += Vector2(0,25)
	check(scene.current.origin == planted,"lane stays anchored after caster moves")
	scene.immune = 0
	var before_hp: int = scene.health
	scene.hurt()
	check(scene.health == before_hp-1,"Current is not a shield")
	scene.current.tick(6.01,scene.current.length)
	check(scene.current.duration == 0 and scene.current.factors(inside,Vector2.RIGHT,true) == Vector2.ONE,"Current expires cleanly")
	scene.current.reset()
	scene.player=Vector2(320,385)
	scene.current_hover=Vector2(700,385)
	scene.aim = Vector2.RIGHT
	scene.blockers.assign([Rect2(390,370,20,30)])
	scene.support_cd=0
	key(scene,KEY_2)
	key(scene,KEY_2,false)
	check(scene.support_cd==0 and not scene.current.pending(),"placement through cover rejects without cooldown")
	check(scene.current_placement(Vector2(700,385)).is_equal_approx(Vector2(470,385)), "ground placement clamps to 6 meters")
	scene.blockers.assign([Rect2(390,397,20,10)])
	scene.current_hover=scene.player
	var thin_reach: float = scene.current_reach(scene.player,Vector2.RIGHT)
	check(thin_reach > 69 and thin_reach < 70.1,"off-center thin cover clips full displayed lane, missed by the old rays")
	key(scene,KEY_2)
	key(scene,KEY_2,false)
	check(scene.current.pending() and is_equal_approx(scene.current.length,thin_reach),"the cast locks the preview footprint")
	scene.current.tick(.45,thin_reach)
	check(scene.current.factors(Vector2(450,410),Vector2.RIGHT,true) == Vector2.ONE,"actor behind thin cover receives no effect")
	check(scene.current.factors(Vector2(360,410),Vector2.RIGHT,true).x > 1.0,"actor in front of thin cover still receives the effect")
	scene.current.reset()
	scene.blockers.clear()
	scene.aim = Vector2.RIGHT
	key(scene,KEY_2)
	key(scene,KEY_2,false)
	check(scene.current.pending(),"clear placement starts windup")
	scene.blockers.assign([Rect2(310,365,25,45)])
	for i in range(27):
		scene._physics_process(1.0/60)
	check(not scene.current.pending() and scene.current.duration == 0 and scene.support_cd == 0,"cover rechecked at activation, invalid cast spends nothing")
	scene.blockers.clear()
	scene.refresh_nav()
	scene.immune = 0.0
	scene.hurt(99)
	check(scene.state == "down", "defeat state triggers")
	key(scene,KEY_R)
	check(scene.state == "active" and scene.health == 5, "defeat resets current room")
	var rolls := {}
	for draw_index in range(30):
		scene.begin_mission()
		rolls[scene.boss_name] = true
	check(rolls.size() == 2 and rolls.has("Fuse") and rolls.has("Protocol Siege"), "normal runs draw one of both approved Apexes")
	scene.begin_mission("Protocol Siege")
	scene.load_room(2)
	scene.player = scene.boss - Vector2(185,0)
	scene.tick_boss(1.31)
	var lane_on: Vector2 = scene.siege_origin.lerp(scene.target,0.45)
	check(scene.phase == "warning" and scene.boss_hits(lane_on) and not scene.boss_hits(lane_on+Vector2(0,65)), "Siege locks a dodgeable lane instead of Fuse's radius")
	key(scene,KEY_R)
	check(scene.boss_name == "Protocol Siege" and scene.squad.active.size() == 4, "room retry keeps the draw and exactly one Apex")
	scene.begin_mission("Fuse")
	scene.rooms[0]["defeat_target"] = 10
	scene.load_room(0)
	check(scene.defeat_target == 10 and scene.defeats == 0, "authored checkpoint reads a 10-defeat target")
	var first: Dictionary = scene.sentries[0]
	for count in range(10):
		scene.damage_rival(first,99)
		scene.check_clear()
		if count < 9:
			check(not scene.unlocked and scene.defeats == count + 1, "counter holds exit until defeat %d" % (count+2))
			scene._physics_process(6.1)
	check(scene.unlocked and scene.defeats == 10 and first.hp == 0 and scene.squad.active.size() == 3, "target completes objective, despawns remaining opponents, no further returns")
	scene.state = "select"
	scene.apply_dock("mode",true)
	scene.apply_dock("use")
	check(scene.state == "brief", "phone dock deploy works without a keyboard")
	scene.apply_dock("use")
	check(scene.state == "active", "phone dock continues story")
	scene.apply_dock("right",true)
	check(scene.axis() == Vector2.RIGHT, "holding phone control steers")
	scene.apply_dock("right",false)
	check(scene.axis() == Vector2.ZERO, "releasing phone control clears input")
	scene.apply_dock("ability")
	check(scene.current.aiming and scene.support_cd == 0,"phone Ability enters Current aim mode")
	scene.apply_dock("use")
	check(not scene.current.aiming and scene.current.pending() and scene.support_cd == 0,"phone Use starts the same Current windup")
	scene.apply_dock("left",true)
	scene.apply_dock("mode",false)
	check(scene.web_directions.is_empty(), "orientation or visibility changes clear held directions")
	scene.begin_mission("Fuse")
	scene.state = "active"
	var enemy: Dictionary = scene.sentries[0]
	var before_push: Vector2 = enemy.position
	scene.player = before_push-Vector2(125,0)
	scene.aim = Vector2.RIGHT
	scene.strike()
	check(enemy.hp == 2 and enemy.position.x > before_push.x, "Impulse deals light damage and modestly moves the enemy")
	var start := Vector2(275,385)
	scene.blockers.clear()
	scene.props.clear()
	scene.refresh_nav()
	scene.current.prepare(start,Vector2.RIGHT,200)
	scene.current.tick(.45,200)
	scene.current.tick(.55,200)
	scene.player = start+Vector2(10,0)
	scene.player_velocity = Vector2(222,0)
	verify_displacement(scene,start)
	scene.load_room(0)
	check(scene.current.pose_row() == -1 and scene.current.duration == 0, "reset clears pending or active Current state")
	print("RESULT: %s passed; %s failed" % [ok,failures])
	quit(0 if failures == 0 else 1)


func verify_displacement(scene: Node, start: Vector2) -> void:
	var at := start+Vector2(10,0)
	scene.step_player(Vector2.RIGHT,.1)
	check(scene.player.distance_to(at) > 27,"Current changes actual Kika traversal, not just a multiplier")
	var ally_base: Vector2 = at+Vector2(10,0)
	var rival_base: Vector2 = at+Vector2(75,0)
	scene.ai_velocity["test-ally"] = Vector2(120,0)
	scene.ai_velocity["test-rival"] = Vector2(-120,0)
	var ally_next: Vector2 = scene.steer(ally_base,ally_base+Vector2(180,0),120,.1,true,"test-ally")
	var rival_next: Vector2 = scene.steer(rival_base,rival_base-Vector2(180,0),120,.1,false,"test-rival")
	check(is_equal_approx(ally_next.x-ally_base.x,15.0),"real AI steering travels farther with the flow")
	check(is_equal_approx(rival_base.x-rival_next.x,8.4),"real AI steering travels less against the flow")
	scene.ai_velocity["test-ally"] = Vector2.ZERO
	scene.ai_velocity["test-rival"] = Vector2.ZERO
	ally_next = scene.steer(ally_base,ally_base+Vector2(180,0),120,.1,true,"test-ally")
	rival_next = scene.steer(rival_base,rival_base-Vector2(180,0),120,.1,false,"test-rival")
	check(is_equal_approx(ally_next.x-ally_base.x,10.5) and is_equal_approx(rival_base.x-rival_next.x,4.5),"actual steering acceleration applies team-specific rates from rest")
