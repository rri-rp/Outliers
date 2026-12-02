extends SceneTree
## INTEGRATION-01 headless smoke: shared contracts without booting
## the full scene. Covers roster integrity, profile validation for
## all 11 fighters, action-phase legality, squad/boss rules, and
## the mission event chain. Run via qa/run.sh (after smoke.gd).

var failures := 0
var cases := 0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, what: String) -> void:
	cases += 1
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1


func _run() -> void:
	var roster := OutliersRoster.new()
	expect(roster.load_roster(), "roster.json loads")
	expect(roster.characters.size() == 11, "roster holds the RESPARK ELEVEN")
	expect(roster.non_apex_ids().size() == 9, "nine Standards on the roster")
	expect(roster.apex_ids().size() == 2, "two Apex fighters on the roster")

	var squad := ["kika", "tensile", "rig"]
	var pool := roster.enemy_pool_for(squad)
	expect(pool.size() == 6, "enemy pool is the 6 Standards outside the squad")
	var overlap := false
	for char_id in pool:
		if squad.has(char_id):
			overlap = true
	expect(not overlap, "enemy pool never overlaps the squad")

	# Every fighter resolves to a contract-valid profile.
	var all_valid := true
	for c in roster.characters:
		var cid := String(c.get("id", ""))
		var errors := OutliersActorContract.validate_profile(roster.kit_for(cid))
		if not errors.is_empty():
			all_valid = false
			print("  profile %s errors: %s" % [cid, str(errors)])
	expect(all_valid, "all 11 profiles validate against the contract")

	var bad := {"id": "broken", "name": "Broken", "hp": 0.0, "energy_max": 100.0, "speed": 170.0, "tier": "Standard", "basic": {"id": "x", "damage": 1, "cooldown_s": 1.0, "energy_cost": 0}}
	expect(not OutliersActorContract.validate_profile(bad).is_empty(), "validator rejects a zero-hp profile")
	expect(not OutliersActorContract.validate_profile({}).is_empty(), "validator rejects an empty profile")

	# Action lifecycle legality.
	var p := OutliersActorContract.ActionPhase
	expect(OutliersActorContract.is_legal_transition(p.IDLE, p.STARTUP), "IDLE -> STARTUP is legal")
	expect(OutliersActorContract.is_legal_transition(p.STARTUP, p.COMMIT), "STARTUP -> COMMIT is legal")
	expect(OutliersActorContract.is_legal_transition(p.STARTUP, p.IDLE), "STARTUP cancel -> IDLE is legal")
	expect(OutliersActorContract.is_legal_transition(p.COMMIT, p.RECOVERY), "COMMIT -> RECOVERY is legal")
	expect(OutliersActorContract.is_legal_transition(p.RECOVERY, p.IDLE), "RECOVERY -> IDLE is legal")
	expect(not OutliersActorContract.is_legal_transition(p.IDLE, p.COMMIT), "IDLE -> COMMIT is illegal")
	expect(not OutliersActorContract.is_legal_transition(p.COMMIT, p.STARTUP), "COMMIT -> STARTUP is illegal")
	expect(not OutliersActorContract.is_legal_transition(p.COMMIT, p.IDLE), "COMMIT cannot cancel to IDLE")
	expect(OutliersActorContract.animation_for_phase(p.STARTUP, false) == "windup", "STARTUP maps to windup animation")
	expect(OutliersActorContract.animation_for_phase(p.IDLE, true) == "move", "idle-moving maps to move animation")

	# Squad legality.
	expect(OutliersActorContract.is_legal_squad(squad, 3, roster.apex_ids()), "Kika/Tensile/Rig is a legal squad")
	expect(not OutliersActorContract.is_legal_squad(["kika", "rig"], 3, roster.apex_ids()), "two-fighter squad is illegal")
	expect(not OutliersActorContract.is_legal_squad(["kika", "kika", "rig"], 3, roster.apex_ids()), "duplicate squad member is illegal")
	expect(not OutliersActorContract.is_legal_squad(["kika", "rig", "fuse"], 3, roster.apex_ids()), "Apex in squad is illegal")

	# Boss eligibility / Protocol identity exclusion.
	var boss_pool := ["fuse", "protocol_siege"]
	expect(OutliersActorContract.boss_pool_for(squad, boss_pool).size() == 2, "default squad can face either Apex")
	expect(OutliersActorContract.boss_pool_for(["kika", "protocol_support", "rig"], boss_pool) == ["fuse"], "Siege excluded vs Protocol Support")
	expect(OutliersActorContract.boss_pool_for(["fuse", "kika", "rig"], boss_pool) == ["protocol_siege"], "Fuse excluded vs Fuse squad")
	expect(OutliersActorContract.boss_pool_for(["fuse", "protocol_support", "rig"], boss_pool) == ["protocol_siege"], "double-exclusion falls back to Siege")

	# Mission event chain.
	var mission_text := FileAccess.get_file_as_string("res://data/mode_mission.json")
	var mission: Variant = JSON.parse_string(mission_text)
	expect(mission is Dictionary, "mode_mission.json parses")
	var events := OutliersEvents.new()
	var completed: Array = []
	events.level_complete.connect(func(level: int) -> void: completed.append(level))
	events.reset_for_run(mission if mission is Dictionary else {})
	expect(events.level == 1 and events.defeat_target == 10, "mission resets to L1 with defeat target 10")
	for i in range(10):
		events.record_defeat()
	expect(completed.has(1), "10 defeats complete L1")
	events.start_level(2)
	expect(events.objectives_left == 3, "L2 starts with three objectives")
	for i in range(3):
		events.record_objective_destroyed()
	expect(completed.has(2), "destroying all objectives completes L2")
	events.start_level(3)
	expect(not events.extraction_open, "extraction closed before boss defeat")
	events.record_boss_defeated()
	expect(completed.has(3) and events.extraction_open, "boss defeat completes L3 and opens extraction")
	expect(events.objective_line().contains("extraction"), "objective line points to extraction after boss")

	# Input contract shape.
	var input := OutliersActorContract.empty_input()
	expect(input.has("move") and input.has("basic") and input.has("ability_4"), "empty input carries move/basic/A4 slots")

	print("INTEGRATION_SMOKE_RESULT %d/%d passed" % [cases - failures, cases])
	quit(0 if failures == 0 else 1)
