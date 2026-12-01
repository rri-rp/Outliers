class_name OutliersStory
extends RefCounted
## Briefing / story cards. Training-frame story: a normal training day
## in the Newtown Training Block. One card per level, plus the select
## intro and the results line. Keep the words plain — the Director
## writes the final copy; these cards carry the shape.

static func intro() -> String:
	return "NEWTOWN TRAINING BLOCK\nWe are training today. Pick your squad of three — then run the block.\nOne Apex is waiting at the end. You will not know which one until the door opens."


static func briefing(level: int, boss_name: String = "") -> String:
	match level:
		1:
			return "LEVEL 1 — ELIMINATION\nDefeat 10. They keep coming back on a delay, and there is never two of the same fighter at once.\nFour or five on the floor at a time. Make it count."
		2:
			return "LEVEL 2 — BREACH\nThree shielded conduits power this floor. Break them while the floor fights back.\nObjectives do not rebuild. Enemies do."
		3:
			return "LEVEL 3 — BOSS\n%s is waiting. No more pool, no more counter — just the Apex.\nBeat the boss, reach extraction, run over." % boss_name
	return ""


static func results_text(won: bool, stats: Dictionary) -> String:
	var head := "RUN COMPLETE — EXTRACTION REACHED" if won else "RUN OVER — SQUAD DOWN"
	return "%s\nBoss: %s   Difficulty: %s\nTime: %.1fs   Defeats: %d   Abilities used: %d   Objectives broken: %d\nPress Enter for the menu, R to run it again." % [
		head,
		String(stats.get("boss_name", "—")),
		String(stats.get("difficulty", "—")),
		float(stats.get("time_s", 0.0)),
		int(stats.get("defeats", 0)),
		int(stats.get("abilities", 0)),
		int(stats.get("objectives", 0)),
	]
