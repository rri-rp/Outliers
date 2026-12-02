extends SceneTree
## Headless smoke test for the OUTLIERS shell (SP-05).
## Mirrors the Kika pilot's qa/smoke.gd: boot the scene, drive it with
## simulated keys, expect the flow. Run with qa/run.sh.
## Real combat is tested once (J attack defeats an enemy); the rest of
## the flow uses the debug hooks so the suite stays fast.

const MAIN := preload("res://scenes/main.tscn")
var shell: Node2D
var failures := 0
var cases := 0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, what: String) -> void:
	cases += 1
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1


func ticks(count: int) -> void:
	for _i in range(count):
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
	await ticks(2)


func _run() -> void:
	shell = MAIN.instantiate()
	root.add_child(shell)
	await ticks(6)

	expect(shell.screen == "menu", "boots to menu")
	await tap(KEY_2)
	expect(shell.difficulty == "normal", "key 2 selects Normal difficulty")
	await tap(KEY_ENTER)
	await ticks(4)
	expect(shell.screen == "select", "Enter moves menu -> select")
	expect(shell.selected_ids == ["kika", "tensile", "rig"], "default squad is Kika + Tensile + Rig")
	await tap(KEY_ENTER)
	await ticks(4)
	expect(shell.screen == "briefing", "Enter starts the run and shows the L1 briefing")
	expect(shell.events.level == 1, "run starts at level 1")
	expect(shell.boss_id == "fuse" or shell.boss_id == "protocol_siege", "boss is picked at random from the two Apex fighters")
	await tap(KEY_ENTER)
	await ticks(4)
	expect(shell.screen == "game", "Enter begins level 1")
	expect(shell.members.size() == 3, "squad of 3 spawns")
	var l1_props := 0
	for o in shell.objectives:
		if o.alive and bool(o.get_meta("prop", false)):
			l1_props += 1
	expect(l1_props == 3, "L1 room is dressed with three prop crates")
	expect(shell.live_enemies.size() == 2, "two enemies live at run start (floor cap)")

	# Real combat: put the whole squad next to an enemy and hold J.
	var foe: Node = shell.live_enemies[0]
	var foe_id: String = foe.character_id
	var offsets := [Vector2(60, 0), Vector2(-70, 30), Vector2(60, 60)]
	for i in range(shell.members.size()):
		shell.members[i].position = foe.position + offsets[i % offsets.size()]
	key(KEY_J, true)
	var defeated := false
	for i in range(600):
		await ticks(2)
		if shell.events.defeats >= 1:
			defeated = true
			break
	key(KEY_J, false)
	await ticks(4)
	expect(defeated, "real combat defeats an enemy (J attack)")
	expect(not shell.respawn.is_live(foe_id), "defeated fighter does not come back instantly")
	var seen_ids := {}
	for e in shell.live_enemies:
		seen_ids[String(e.character_id)] = true
	expect(seen_ids.size() == shell.live_enemies.size(), "no duplicate fighters live at once")
	expect(shell.live_enemies.size() == 2, "the floor refills to 2 after a defeat")

	# Fast-forward L1 -> L2 briefing.
	shell.debug_add_defeats(9)
	await ticks(4)
	expect(shell.screen == "briefing" and shell.events.level == 2, "10 defeats complete L1 and open the L2 briefing")
	await tap(KEY_ENTER)
	await ticks(4)
	expect(shell.screen == "game" and shell.events.level == 2, "Enter begins level 2")
	var live_objectives := 0
	for o in shell.objectives:
		if o.alive and not bool(o.get_meta("prop", false)):
			live_objectives += 1
	expect(live_objectives == 3, "L2 has three breach objectives")
	var l2_props := 0
	for o in shell.objectives:
		if o.alive and bool(o.get_meta("prop", false)):
			l2_props += 1
	expect(l2_props == 3, "L2 room adds prop crates beside the conduits")
	expect(shell.tilemap.get_cell_atlas_coords(0, Vector2i(0, 0)) == Vector2i(3, 0), "L2 room retiles with a hazard north edge")

	# Breach -> L3 briefing.
	shell.debug_destroy_objectives()
	await ticks(4)
	expect(shell.screen == "briefing" and shell.events.level == 3, "breaking all objectives opens the L3 briefing")
	await tap(KEY_ENTER)
	await ticks(4)
	expect(shell.screen == "game" and shell.events.level == 3, "Enter begins level 3")
	expect(shell.boss != null and shell.boss.alive, "the Apex boss spawns in L3")
	var l3_props := 0
	for o in shell.objectives:
		if o.alive and bool(o.get_meta("prop", false)):
			l3_props += 1
	expect(l3_props == 2, "L3 boss arena is dressed with prop crates")
	expect(shell.tilemap.get_cell_atlas_coords(0, Vector2i(0, 5)) == Vector2i(3, 0), "L3 room retiles with a hazard west edge")
	expect(shell.boss_id == "fuse" or shell.boss_id == "protocol_siege", "boss is one of the two Apex fighters")

	# Boss down -> extraction -> win.
	shell.debug_damage_boss(9999.0)
	await ticks(4)
	expect(shell.events.extraction_open, "boss defeat opens extraction")
	var leader: Node = shell.members[shell.controlled_index]
	leader.position = shell.EXTRACTION_POS
	await ticks(10)
	expect(shell.screen == "results" and shell.game_won, "reaching extraction ends the run as a win")

	# Hard difficulty scaling.
	shell.debug_start_run("hard", ["kika", "tensile", "rig"])
	await ticks(4)
	expect(shell.screen == "briefing", "debug start opens the L1 briefing on Hard")
	await tap(KEY_ENTER)
	await ticks(4)
	var hard_hp := float(shell.live_enemies[0].max_hp)
	expect(absf(hard_hp - 150.0) < 0.01, "Hard scales enemy HP x1.5 (100 -> 150)")

	# Boss randomizer distribution.
	var seen_bosses := {}
	for i in range(30):
		seen_bosses[shell.pick_boss()] = true
	expect(seen_bosses.has("fuse") and seen_bosses.has("protocol_siege"), "boss randomizer picks both Fuse and Protocol Siege over 30 runs")

	# Boss never mirrors the squad: Siege is excluded vs Protocol Support,
	# Fuse is excluded when Fuse is in the squad.
	shell.squad_ids = ["kika", "protocol_support", "rig"]
	var siege_seen := false
	for i in range(30):
		if shell.pick_boss() == "protocol_siege":
			siege_seen = true
	expect(not siege_seen, "Protocol Siege never bosses a squad fielding Protocol Support")
	shell.squad_ids = ["fuse", "kika", "rig"]
	var fuse_seen := false
	for i in range(30):
		if shell.pick_boss() == "fuse":
			fuse_seen = true
	expect(not fuse_seen, "Fuse never bosses a squad fielding Fuse")
	shell.squad_ids = ["kika", "tensile", "rig"]

	# Undersized squads cannot start a run.
	shell._to_select()
	await ticks(2)
	shell.debug_start_run("normal", ["kika", "rig"])
	await ticks(4)
	expect(shell.screen == "select", "undersized squad does not start a new run")
	shell.debug_start_run("normal", ["kika", "tensile", "rig"])
	await ticks(4)
	expect(shell.screen == "briefing", "full squad of 3 starts a run")
	await tap(KEY_ENTER)
	await ticks(4)
	expect(shell.screen == "game", "Enter begins level 1 after squad-size checks")

	# Pause and control switching.
	await tap(KEY_ESCAPE)
	await ticks(4)
	expect(shell.screen == "pause" and paused, "Esc pauses the run")
	await tap(KEY_ESCAPE)
	await ticks(4)
	expect(shell.screen == "game" and not paused, "Esc resumes the run")
	var before: int = shell.controlled_index
	await tap(KEY_TAB)
	await ticks(4)
	expect(shell.controlled_index != before, "Tab switches the controlled fighter")

	print("SHELL_SMOKE_RESULT %d/%d passed" % [cases - failures, cases])
	shell.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)
