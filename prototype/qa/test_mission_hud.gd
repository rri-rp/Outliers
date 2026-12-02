extends SceneTree
const Hud := preload("res://runtime/mission_hud.gd")
const Mission := preload("res://runtime/main.tscn")
var count := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, summary: String) -> void:
	count += 1
	if not ok:
		failures += 1
	print(("PASS " if ok else "FAIL ") + summary)

func run() -> void:
	var board := Rect2(74,155,1132,455)
	var m = Mission.instantiate()
	root.add_child(m)
	check(m.state == "select", "real mission scene opens at squad selection")
	m.begin_mission("Fuse")
	m.load_room(0)
	var view := Hud.objective(m.room.goal,m.unlocked,m.carrying,m.defeats,m.defeat_target,m.boss_name)
	check(view.detail == "0 / %d defeats" % m.defeat_target and view.marker == "", "checkpoint reads the runtime counter, without labeling targets")
	view = Hud.objective("clear",false,false,11,10,"Fuse")
	check(view.detail == "10 / 10 defeats", "counter does not overfill")
	m.load_room(1)
	m.state = "active"
	view = Hud.objective(m.room.goal,m.unlocked,m.carrying,0,0,m.boss_name)
	check(view.marker == "CORE" and m.mission_target(view.marker) == m.core, "relay pickup uses authored location")
	m.player = m.core + Vector2(Hud.CORE_RADIUS+1,0)
	check(Hud.interaction(view,m.player,m.core) == "", "no early pickup prompt")
	m.interact()
	check(not m.carrying, "actual interaction also rejects out-of-range pickup")
	m.player = m.core + Vector2(Hud.CORE_RADIUS,0)
	check(Hud.interaction(view,m.player,m.core) == "Take relay", "pickup cue matches interaction radius")
	m.interact()
	view = Hud.objective(m.room.goal,m.unlocked,m.carrying,0,0,m.boss_name)
	check(m.carrying and view.marker == "SOCKET" and m.mission_target(view.marker) == m.socket, "pickup changes the live goal to socket")
	m.player = m.socket + Vector2(Hud.SOCKET_RADIUS+1,0)
	check(Hud.interaction(view,m.player,m.socket) == "", "no early insertion prompt")
	m.interact()
	check(m.carrying and not m.unlocked, "actual interaction rejects out-of-range insertion")
	m.player = m.socket + Vector2(Hud.SOCKET_RADIUS,0)
	check(Hud.interaction(view,m.player,m.socket) == "Insert relay", "socket cue matches its own radius")
	m.interact()
	view = Hud.objective(m.room.goal,m.unlocked,m.carrying,0,0,m.boss_name)
	check(m.unlocked and view.marker == "EXIT", "delivery replaces socket with exit")
	check(Hud.interaction(view,m.exit_world+Vector2(64,0),m.exit_world) == "", "exit cue is not global")
	check(Hud.interaction(view,m.exit_world+Vector2(63,0),m.exit_world) == "Proceed at exit", "exit cue appears at its exact boundary")
	m.player = m.exit_world + Vector2(64,0)
	m.interact()
	check(m.index == 1, "remote exit interaction does not advance")
	m.player = m.exit_world + Vector2(63,0)
	m.interact()
	check(m.index == 2 and m.state == "brief", "interact advances at the same exact exit boundary")
	view = Hud.objective("boss",false,false,0,0,"Protocol Siege")
	check(view.action == "Defeat Protocol Siege" and view.marker == "APEX", "Apex title follows the runtime encounter")
	check(Hud.interaction(view,Vector2.ZERO,Vector2.ZERO) == "", "combat target does not invite Use")
	var mark := Hud.track_point(Vector2(1400,350),Vector2.ZERO,board)
	check(mark.edge and mark.direction == Vector2.RIGHT and mark.point.x < board.end.x, "offscreen goal has a bounded right-edge arrow")
	mark = Hud.track_point(Vector2(95,350),Vector2(400,0),board)
	check(mark.edge and mark.direction == Vector2.LEFT, "camera may put a target off the left edge")
	mark = Hud.track_point(Vector2(1400,350),Vector2(450,0),board)
	check(not mark.edge and mark.point == Vector2(950,350), "marker returns to the correct world position as camera scrolls")
	print("%d/%d objective HUD checks passed" % [count-failures,count])
	quit(1 if failures else 0)
