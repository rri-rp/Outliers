extends RefCounted
## Read-only view of mission state. Coordinates are in the logical viewport.
const CORE_RADIUS := 51.0
const SOCKET_RADIUS := 53.0
const EXIT_RADIUS := 63.0
const STAGES := ["Checkpoint", "Relay run", "Apex contact"]

static func objective(goal: String, exit_open: bool, carrying: bool, defeats: int, required: int, apex: String) -> Dictionary:
	if exit_open:
		return {"action":"Reach the exit", "detail":"Route open", "marker":"EXIT", "tone":"ready"}
	match goal:
		"clear":
			return {"action":"Clear the checkpoint", "detail":"%d / %d defeats" % [clampi(defeats, 0, maxi(required, 0)), required], "marker":"", "tone":"ready"}
		"deliver":
			if carrying:
				return {"action":"Deliver the relay", "detail":"Carry the core to the socket", "marker":"SOCKET", "tone":"relay"}
			return {"action":"Recover the relay", "detail":"Move to the core and pick it up", "marker":"CORE", "tone":"relay"}
		"boss":
			return {"action":"Defeat " + apex, "detail":"Evade the warning. Strike on recovery.", "marker":"APEX", "tone":"danger"}
	return {"action":"Follow the mission", "detail":"", "marker":"", "tone":"ready"}

static func interaction(view: Dictionary, player: Vector2, location: Vector2) -> String:
	match String(view.marker):
		"CORE": return "Take relay" if player.distance_to(location) <= CORE_RADIUS else ""
		"SOCKET": return "Insert relay" if player.distance_to(location) <= SOCKET_RADIUS else ""
		"EXIT": return "Proceed at exit" if player.distance_to(location) <= EXIT_RADIUS else ""
	return ""

static func track_point(world: Vector2, camera: Vector2, board: Rect2) -> Dictionary:
	var screen := world - camera
	var safe := board.grow(-27.0)
	var point := screen.clamp(safe.position, safe.end)
	return {"point": point, "edge":not point.is_equal_approx(screen), "direction":(screen-point).normalized()}
