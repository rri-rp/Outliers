class_name OutliersEvents
extends RefCounted
## Objective state machine for one run.
## L1 Elimination: defeat the target count (respawning pool).
## L2 Breach: destroy every objective.
## L3 Boss: defeat the Apex, then reach extraction.
signal level_complete(level: int)

var level: int = 1
var defeats: int = 0
var defeat_target: int = 10
var objectives_total: int = 3
var objectives_left: int = 3
var boss_defeated: bool = false
var extraction_open: bool = false


func reset_for_run(mission: Dictionary) -> void:
	level = 1
	defeats = 0
	defeat_target = int(mission.get("levels", {}).get("1", {}).get("defeat_target", 10))
	objectives_total = int(mission.get("levels", {}).get("2", {}).get("objectives", 3))
	objectives_left = objectives_total
	boss_defeated = false
	extraction_open = false


func start_level(n: int) -> void:
	level = n
	if n == 2:
		objectives_left = objectives_total
	if n == 3:
		boss_defeated = false


func record_defeat() -> void:
	defeats += 1
	if level == 1 and defeats >= defeat_target:
		level_complete.emit(1)


func record_objective_destroyed() -> void:
	objectives_left = maxi(0, objectives_left - 1)
	if level == 2 and objectives_left <= 0:
		level_complete.emit(2)


func record_boss_defeated() -> void:
	boss_defeated = true
	extraction_open = true
	level_complete.emit(3)


func objective_line() -> String:
	match level:
		1:
			return "LEVEL 1 — ELIMINATION   Defeats: %d / %d" % [defeats, defeat_target]
		2:
			return "LEVEL 2 — BREACH   Conduits left: %d / %d" % [objectives_left, objectives_total]
		3:
			if extraction_open:
				return "LEVEL 3 — BOSS DOWN   Reach extraction"
			return "LEVEL 3 — BOSS   Defeat the Apex"
	return ""
