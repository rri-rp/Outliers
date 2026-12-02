extends Node2D
## Prototype timings only. Room content is editable separately from this runtime.
const BOARD := Rect2(74, 155, 1132, 455)
const PLAY_FLOOR := Rect2(74, 260, 1132, 350)
const START := Vector2(190, 385)
const EXIT := Vector2(1150, 390)
const TEAL := Color("#79ebcc")
const BLUE := Color("#8fbfff")
const AMBER := Color("#ffd187")
const HOT := Color("#ff8073")
const MUTED := Color("#98afc0")
const INK := Color("#edf3fb")
const Squad := preload("res://runtime/squad.gd")
const DIFFICULTIES := ["Assist","Standard","Challenge"]
const PROFILE := {
	"Kika": {"label":"CURRENT","hint":"Aim a directional movement lane"},
	"Rig": {"label":"POWER SURGE","hint":"Empower your next two pulses"},
	"Tensile": {"label":"HARDEN","hint":"Brace against pressure and clear space"}
}
const SELECT_BOX := Rect2(307,115,666,464)
const ACTIONS := { "fire":Vector2(1136,587), "ability":Vector2(1031,627), "dash":Vector2(1158,676), "use":Vector2(1240,610) }
const STICK := Vector2(130,607)
const Nav := preload("res://runtime/combat_nav.gd")
const CurrentCast := preload("res://runtime/current_cast.gd")
const Motion := preload("res://runtime/combat_motion.gd")
const KIKA_ART_PATH := "res://art/kika_action_v2.png"
const CURRENT_ART_PATH := "res://art/kika_current_pilot.png"
const ATLAS_CELL := Vector2(256,288)
const ATLAS_PIVOT := Vector2(128,267)

@export_file("*.json") var room_source := "res://content/rooms.json"
var rooms: Array
var cast: Dictionary
var room: Dictionary
var blockers: Array[Rect2]
var sentries: Array[Dictionary]
var index := 0
var state := "active"
var player := START
var ally := START + Vector2(-50, 55)
var boss := Vector2.ZERO
var core := Vector2.ZERO
var socket := Vector2.ZERO
var target := Vector2.ZERO
var aim := Vector2.RIGHT
var health := 5
var boss_hp := 8
var carrying := false
var unlocked := false
var phase := "idle"
var phase_time := 0.0
var elapsed := 0.0
var immune := 0.0
var attack_cd := 0.0
var support_cd := 0.0
var support_flash := 0.0
var current := CurrentCast.new()
var player_velocity := Vector2.ZERO
var ai_velocity := {}
var current_hover := START
var dash_cd := 0.0
var dash_time := 0.0
var dash_dir := Vector2.ZERO
var attack_flash := 0.0
var ally_timer := 0.0
var second_timer := 0.0
var nav := Nav.new()
var floor_area := PLAY_FLOOR
var exit_world := EXIT
var camera_offset := Vector2.ZERO
var ally_motion := [Motion.new(),Motion.new()]
var trails: Array[Dictionary] = []
var motion := Motion.new()
var kika_atlas: Texture2D
var current_atlas: Texture2D
var hit_at := Vector2.ZERO
var hit_end := Vector2.ZERO
var show_atlas := true
var squad := Squad.new()
var selected := "Kika"
var difficulty := 1
var ally_two := START + Vector2(-70, -42)
var bonus_pulses := 0
var touch_mode := false
var touch_id := -1
var touch_drag := Vector2.ZERO
var web_directions: Dictionary = {}
var web_dock := false
var web_input_callback: JavaScriptObject
var displayed_telegraph := 0.83
var transition_title := ""
var transition_copy := ""
var props: Array[Dictionary] = []
var ally_hp: Array[int] = [3,3]
var boss_name := "Fuse"
var boss_rng := RandomNumberGenerator.new()
var siege_origin := Vector2.ZERO
var defeat_target := 0
var defeats := 0

func _ready() -> void:
	if ResourceLoader.exists(KIKA_ART_PATH,"Texture2D"):
		kika_atlas = ResourceLoader.load(KIKA_ART_PATH,"Texture2D") as Texture2D
	if ResourceLoader.exists(CURRENT_ART_PATH,"Texture2D"):
		current_atlas = ResourceLoader.load(CURRENT_ART_PATH,"Texture2D") as Texture2D
	if OS.has_feature("web"):
		web_input_callback = JavaScriptBridge.create_callback(web_input)
		var window := JavaScriptBridge.get_interface("window")
		window.outliersTouch = web_input_callback
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(room_source))
	if not parsed is Dictionary or not parsed.has("cast") or not parsed.has("rooms"):
		state = "bad data"
		return
	cast = parsed.cast
	rooms = parsed.rooms
	boss_rng.randomize()
	boss_name = String(cast.get("boss","Fuse"))
	if not valid_cast() or rooms.size() != 3 or [rooms[0].goal, rooms[1].goal, rooms[2].goal] != ["clear", "deliver", "boss"]:
		state = "bad data"
		return
	load_room(0)
	state = "select"

func valid_cast() -> bool:
	var seen := {}
	for slot in ["player", "ally", "boss"]:
		var id: String = String(cast.get(slot, "")).strip_edges().to_lower()
		if id.begins_with("protocol "):
			id = "protocol"
		if id.is_empty() or seen.has(id):
			return false
		seen[id] = true
	# The only authored player atlas/control profile included in this checkpoint is Kika.
	return String(cast.player) == "Kika"

func xy(value: Array) -> Vector2:
	return Vector2(value[0], value[1])

func load_room(next_index: int) -> void:
	index = next_index
	room = rooms[index]
	var default_width := 1470.0 if room.id == "entry" else PLAY_FLOOR.size.x
	floor_area = Rect2(PLAY_FLOOR.position,Vector2(clampf(float(room.get("walk_width",default_width)),PLAY_FLOOR.size.x,2400.0),PLAY_FLOOR.size.y))
	exit_world = xy(room.exit) if room.has("exit") else EXIT+Vector2(floor_area.size.x-PLAY_FLOOR.size.x,0)
	exit_world = exit_world.clamp(floor_area.position+Vector2(35,35),floor_area.end-Vector2(35,35))
	camera_offset = Vector2.ZERO
	player_velocity = Vector2.ZERO
	ai_velocity.clear()
	for actor_motion in ally_motion:
		actor_motion.reset()
	state = "active"
	player = START
	ally = START + Vector2(-50, 55)
	ally_two = START + Vector2(-68,-40)
	if not squad.start(selected, boss_name, room.goal == "boss"):
		state = "bad data"
		return
	blockers.clear()
	for r in room.get("obstacles", []):
		blockers.append(Rect2(r[0], r[1], r[2], r[3]))
	props.clear()
	var defaults: Array = [[625,430,100,38,2]] if room.goal == "deliver" else []
	for p in room.get("breakables", defaults):
		props.append({"bounds":Rect2(p[0],p[1],p[2],p[3]),"hp":int(p[4])})
	ally_hp = [3,3]
	sentries.clear()
	for spot in room.get("sentries", []):
		if sentries.size() >= 2:
			break
		var unit: String = squad.reserve[sentries.size() + (2 if room.goal == "deliver" else 0)]
		if squad.add(unit):
			var anchor := xy(spot)
			var lane := sentries.size()
			sentries.append({"id":unit,"position":anchor,"anchor":anchor,"lane":lane,"hp":3,"timer":0.65+0.4*lane,"ready":false,"lock":anchor})
	defeats = 0
	var base_defeats: int = [6,10,10][difficulty] if room.id == "entry" else sentries.size()
	defeat_target = clampi(int(room.get("defeat_target",base_defeats)),sentries.size(),20) if room.goal == "clear" else 0
	health = max_health()
	boss_hp = [6,8,10][difficulty]
	bonus_pulses = 0
	boss = xy(room.get("spawn", [850, 360]))
	core = xy(room.get("core", [420, 450]))
	socket = xy(room.get("socket", [1070, 280]))
	carrying = false
	unlocked = false
	phase = "tracking"
	phase_time = 1.3
	elapsed = 0.0
	immune = 0.0
	attack_cd = 0.0
	support_cd = 0.0
	support_flash = 0.0
	current.reset()
	dash_cd = 0.0
	dash_time = 0.0
	attack_flash = 0.0
	ally_timer = 0.7
	second_timer = 1.02
	trails.clear()
	refresh_nav()
	motion.reset()
	queue_redraw()

func max_health() -> int:
	return [7,5,4][difficulty]

func begin_mission(forced_boss: String = "") -> void:
	boss_name = forced_boss if Squad.APEX.has(forced_boss) else Squad.APEX[boss_rng.randi_range(0,Squad.APEX.size()-1)]
	load_room(0)
	brief_room()

func brief_room() -> void:
	var captions := {
		"clear":"Live training. Score %d defeats while the opposing squad rotates. Then take the east exit." % defeat_target,
		"deliver":"Simulated comms are down. Carry the relay to the socket; the opposing squad will regroup.",
		"boss":"Apex test: %s. Get clear of the warning, then hit during recovery." % boss_name
	}
	transition_title = String(room.title)
	transition_copy = String(room.get("transition", captions.get(room.goal,"Proceed to objective.")))
	state = "brief"

func activate_menu(point: Vector2) -> bool:
	if state == "select":
		for i in range(3):
			if Rect2(350 + i*194,235,180,69).has_point(point):
				selected = Squad.SHOWCASE[i]
				return true
			if Rect2(350 + i*194,350,180,55).has_point(point):
				difficulty = i
				return true
		if Rect2(350,454,568,62).has_point(point):
			begin_mission()
		return true
	if state == "brief":
		if Rect2(350,454,568,62).has_point(point):
			state = "active"
		return true
	if state in ["down","complete"]:
		if Rect2(417,284,446,145).has_point(point):
			retry()
		return true
	return false

func retry() -> void:
	if state == "complete":
		state = "select"
	else:
		load_room(index)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and state == "active" and selected == "Kika" and not event.echo:
		if event.keycode == KEY_ESCAPE and (current.aiming or current.pending()):
			current.cancel()
			return
		if event.keycode in [KEY_2,KEY_Q]:
			if event.pressed:
				begin_current()
			elif current.aiming:
				commit_current()
			return
	if event is InputEventKey and event.pressed and not event.echo and state != "bad data":
		if state == "select":
			match event.keycode:
				KEY_1, KEY_2, KEY_3:
					selected = Squad.SHOWCASE[event.keycode - KEY_1]
				KEY_LEFT:
					difficulty = posmod(difficulty - 1, 3)
				KEY_RIGHT:
					difficulty = posmod(difficulty + 1, 3)
				KEY_ENTER:
					begin_mission()
			return
		if state == "brief":
			if event.keycode in [KEY_ENTER,KEY_E]:
				state = "active"
			return
		match event.keycode:
			KEY_R:
				retry()
			KEY_E:
				interact()
			KEY_Q:
				support()
			KEY_SHIFT:
				dash()
			KEY_F:
				show_atlas = not show_atlas
			KEY_SPACE:
				strike()
	if event is InputEventScreenTouch:
		touch_mode = true
		if event.pressed:
			if activate_menu(event.position):
				return
			if current.aiming and BOARD.has_point(event.position) and (web_dock or event.position.distance_to(STICK) >= 105):
				var near_control := false
				if not web_dock:
					for action in ACTIONS:
						if event.position.distance_to(ACTIONS[action]) < 43:
							near_control = true
				if not near_control:
					aim = player.direction_to(event.position+camera_offset)
					commit_current(event.position+camera_offset)
					return
			if web_dock:
				if state == "active" and BOARD.has_point(event.position):
					aim = player.direction_to(event.position+camera_offset)
					strike()
				return
			if event.position.distance_to(STICK) < 105:
				touch_id = event.index
				touch_drag = (event.position - STICK) / 54.0
			else:
				for action in ACTIONS:
					if event.position.distance_to(ACTIONS[action]) < 43:
						match action:
							"fire":
								touch_aim()
								strike()
							"dash":
								dash()
							"ability":
								support()
							"use":
								interact()
						break
		elif event.index == touch_id:
			touch_id = -1
			touch_drag = Vector2.ZERO
	elif event is InputEventScreenDrag and event.index == touch_id:
		touch_drag = ((event.position - STICK)/54.0).limit_length()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not touch_mode:
		if not activate_menu(event.position):
			if current.aiming:
				return
			aim = player.direction_to(get_global_mouse_position() + camera_offset)
			strike()

func web_input(args: Array) -> void:
	if args.is_empty() or state == "bad data":
		return
	apply_dock(String(args[0]), bool(args[1]) if args.size() > 1 else true)

func apply_dock(action: String, pressed: bool = true) -> void:
	if action == "mode":
		web_dock = pressed
		if not pressed:
			web_directions.clear()
		return
	if action == "reset-directions":
		web_directions.clear()
		return
	if action == "retry" and state not in ["select","brief"]:
		retry()
		return
	if action == "use":
		if current.aiming:
			commit_current()
		elif state == "select":
			begin_mission()
		elif state == "brief":
			state = "active"
		elif state in ["down","complete"]:
			retry()
		else:
			interact()
		return
	if action in ["up","down","left","right"]:
		web_directions[action] = pressed
		return
	if not pressed or state != "active":
		return
	match action:
		"fire":
			touch_aim()
			strike()
		"ability":
			support()
		"dash":
			dash()

func touch_aim() -> void:
	var nearest := 270.0
	for s in sentries:
		var at: Vector2 = s.position
		if s.hp > 0 and player.distance_to(at) < nearest and line_clear(player, at):
			nearest = player.distance_to(at)
			aim = player.direction_to(at)
	if nearest == 270.0 and room.goal == "boss" and not unlocked:
		aim = player.direction_to(boss)

func axis() -> Vector2:
	if web_dock:
		var held := Vector2(float(web_directions.get("right",false))-float(web_directions.get("left",false)),float(web_directions.get("down",false))-float(web_directions.get("up",false)))
		if held != Vector2.ZERO:
			return held.normalized()
	if touch_id != -1:
		return touch_drag.limit_length()
	return Vector2(
		float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
	).normalized()

func walk(from: Vector2, delta: Vector2, radius: float) -> Vector2:
	var p := from
	var limits := floor_area.grow(-radius)
	for edge: Vector2 in [Vector2(delta.x, 0), Vector2(0, delta.y)]:
		var next := (p + edge).clamp(limits.position, limits.end)
		var is_blocked := false
		for rect in blockers:
			if rect.grow(radius).has_point(next):
				is_blocked = true
		for thing in props:
			if thing.hp > 0:
				var bounds: Rect2 = thing.bounds
				if bounds.grow(radius).has_point(next):
					is_blocked = true
		if not is_blocked:
			p = next
	return p

func _physics_process(dt: float) -> void:
	queue_redraw()
	if state != "active":
		return
	elapsed += dt
	var heading := axis()
	if (web_dock or touch_mode) and heading != Vector2.ZERO:
		aim = heading
	current_hover = get_global_mouse_position() + camera_offset
	var mouse_aim := current_hover - player
	if not touch_mode and not web_dock and mouse_aim.length() > 8.0:
		aim = mouse_aim.normalized()
	step_player(heading, dt)
	update_camera()
	immune = maxf(0, immune - dt)
	attack_cd = maxf(0, attack_cd - dt)
	support_cd = maxf(0, support_cd - dt)
	dash_cd = maxf(0, dash_cd - dt)
	support_flash = maxf(0, support_flash - dt)
	var legal_length := current.length
	if current.pending() and current.age+dt >= CurrentCast.WINDUP-CurrentCast.EPS:
		legal_length = current_reach(current.origin,current.direction) if current.origin == player or line_clear(player,current.origin) else 0.0
	if current.tick(dt,legal_length):
		support_cd = CurrentCast.COOLDOWN
	attack_flash = maxf(0, attack_flash - dt)
	var ai_dt := minf(dt,0.08)
	for i in range(trails.size()-1,-1,-1):
		trails[i].life -= dt
		if trails[i].life <= 0:
			trails.remove_at(i)
	squad.tick(dt)
	for i in range(2):
		if ally_hp[i] == 0 and player.distance_to(START) > 82 and squad.add(squad.party[i+1]):
			ally_hp[i] = 3
			if i == 0:
				ally = START + Vector2(-50,55)
			else:
				ally_two = START + Vector2(-68,-40)
	ally_timer -= dt
	second_timer -= dt
	ally = tick_ally(ally,0,ai_dt)
	ally_two = tick_ally(ally_two,1,ai_dt)
	for rival in sentries:
		tick_rival(rival,dt,ai_dt)
	if room.goal == "boss" and not unlocked:
		tick_boss(dt)
	check_clear()

func refresh_nav() -> void:
	var solid: Array[Rect2] = blockers.duplicate()
	for thing in props:
		if thing.hp > 0:
			solid.append(thing.bounds)
	nav.configure(floor_area,solid)

func update_camera() -> void:
	camera_offset.x = clampf(player.x-(BOARD.position.x+BOARD.size.x*0.48),0.0,floor_area.size.x-PLAY_FLOOR.size.x)

func steer(from: Vector2, goal: Vector2, speed: float, dt: float, friendly: bool = true, id: String = "") -> Vector2:
	var wish := nav.next_point(from,goal)-from
	var factor := current.factors(from,wish,friendly)
	var desired := wish.limit_length(speed*factor.x*dt)/dt
	var v: Vector2 = ai_velocity.get(id,desired)
	# Preserve the checkpoint's normal steering outside Current; apply acceleration in the field.
	var rate := 34.0 if desired.length_squared() < v.length_squared() else 30.0
	v = desired if factor == Vector2.ONE else v.move_toward(desired,rate*CurrentCast.UNITS_PER_METER*factor.y*dt)
	ai_velocity[id] = v
	var movement := v * dt
	if movement.length_squared() < 0.1:
		return from
	return walk(from,movement,11)

func trail(from: Vector2, at: Vector2, tint: Color) -> void:
	trails.append({"from":from,"at":at,"color":tint,"life":0.16})

func tick_ally(from: Vector2, lane: int, dt: float) -> Vector2:
	if ally_hp[lane] <= 0:
		ai_velocity.erase("ally%d" % lane)
		return from
	var slot := Vector2(-58,58) if lane == 0 else Vector2(-62,-54)
	var focus: Dictionary = {}
	var range_best := 310.0
	for rival in sentries:
		var distance := player.distance_to(rival.position)
		if rival.hp > 0 and distance < range_best:
			range_best = distance
			focus = rival
	var goal := player+slot
	if not focus.is_empty() and from.distance_to(player) < 226:
		var at: Vector2 = focus.position
		var direction := player.direction_to(at)
		goal = at - direction * (133.0 if lane == 0 else 112.0) + direction.orthogonal() * (47.0 if lane == 0 else -48.0)
		var ready := (ally_timer if lane == 0 else second_timer) <= 0.0
		if ready and from.distance_to(at) <= 145 and line_clear(from,at):
			trail(from-Vector2(0,14),at-Vector2(0,14),BLUE)
			ally_motion[lane].trigger(Motion.Pose.PULSE,at-from,0.20)
			damage_rival(focus,1)
			if lane == 0:
				ally_timer = 2.15
			else:
				second_timer = 2.5
	if room.goal == "boss" and phase == "warning" and boss_hits(from):
		var escape := from - target if boss_name == "Fuse" else (target-siege_origin).orthogonal()
		goal = from+escape.normalized()*122.0
	var next := steer(from,goal,168.0 if lane == 0 else 158.0,dt,true,"ally%d" % lane)
	ally_motion[lane].advance(next-from,dt)
	return next

func tick_rival(rival: Dictionary, dt: float, movement_dt: float) -> void:
	if rival.hp <= 0:
		ai_velocity.erase(String(rival.id))
		var rolling: bool = room.goal == "deliver" or (room.goal == "clear" and defeat_target > sentries.size())
		var anchor: Vector2 = rival.anchor
		if rolling and not unlocked and player.distance_to(anchor) >= 85 and not squad.down.has(Squad.identity(rival.id)):
			var ri := squad.reserve.find(rival.id)
			var unit: String = squad.reserve[posmod(ri+2,squad.reserve.size())]
			if squad.add(unit):
				rival.id = unit
				rival.hp = 3
				rival.position = anchor
				rival.timer = 1.25
				rival.ready = false
		return
	rival.timer -= dt
	var at: Vector2 = rival.position
	var is_rusher: bool = rival.lane == 0
	var distance := at.distance_to(player)
	var range_preferred := 82.0 if is_rusher else 180.0
	var limit := 91.0 if is_rusher else 204.0
	if rival.ready:
		ai_velocity[String(rival.id)] = Vector2.ZERO
		if rival.timer > 0:
			return
		rival.ready = false
		var mark: Vector2 = rival.lock
		var radius := 62.0 if is_rusher else 44.0
		trail(at,mark,HOT)
		if player.distance_to(mark) <= radius and line_clear(at,player):
			hurt()
		if ally.distance_to(mark) <= radius and line_clear(at,ally):
			hurt_ally(0)
		if ally_two.distance_to(mark) <= radius and line_clear(at,ally_two):
			hurt_ally(1)
		rival.timer = [1.65,1.15,0.9][difficulty]
		return
	if distance < 450:
		if distance > range_preferred or not line_clear(at,player):
			var goal := player + player.direction_to(at)*range_preferred*0.70
			rival.position = steer(at,goal,104.0 if is_rusher else 76.0,movement_dt,false,String(rival.id))
		elif distance < range_preferred-35:
			rival.position = steer(at,at+player.direction_to(at)*75.0,81,movement_dt,false,String(rival.id))
	elif at.distance_to(rival.anchor) > 24:
		rival.position = steer(at,rival.anchor,72.0,movement_dt,false,String(rival.id))
	if rival.timer <= 0 and distance <= limit and line_clear(at,player):
		rival.ready = true
		rival.lock = player
		rival.timer = [0.85,0.63,0.48][difficulty]

func step_player(heading: Vector2, dt: float) -> void:
	var base := 164.0 if carrying else 222.0
	var factor := current.factors(player,heading,true)
	var desired := heading * base * factor.x * (0.65 if current.age >= 0.0 else 1.0)
	var rate := 34.0 if desired.length_squared() < player_velocity.length_squared() else 30.0
	if current.planted():
		player_velocity = Vector2.ZERO
	elif selected == "Kika" and factor != Vector2.ONE:
		player_velocity = player_velocity.move_toward(desired,rate*CurrentCast.UNITS_PER_METER*factor.y*dt)
	else:
		player_velocity = desired
	var delta := player_velocity
	if dash_time > 0:
		dash_time -= dt
		delta = dash_dir * 570.0
	var before := player
	player = walk(player, delta * dt, 12)
	motion.advance(player-before,dt)

func rect_hit(start: Vector2, finish: Vector2, rect: Rect2) -> Vector2:
	var first := finish
	var nearest := start.distance_to(finish) + 0.01
	var a := rect.position
	var b := Vector2(rect.end.x,rect.position.y)
	var c := rect.end
	var d := Vector2(rect.position.x,rect.end.y)
	for pair: Array in [[a,b], [b,c], [c,d], [d,a]]:
		var hit: Variant = Geometry2D.segment_intersects_segment(start, finish, pair[0], pair[1])
		if hit != null and start.distance_to(hit) < nearest:
			nearest = start.distance_to(hit)
			first = hit
	return first

func line_clear(start: Vector2, finish: Vector2, check_props: bool = true) -> bool:
	if check_props:
		for thing in props:
			if thing.hp > 0 and rect_hit(start,finish,thing.bounds) != finish:
				return false
	for rect in blockers:
		var a := rect.position
		var b := Vector2(rect.end.x, rect.position.y)
		var c := rect.end
		var d := Vector2(rect.position.x, rect.end.y)
		for pair: Array in [[a,b], [b,c], [c,d], [d,a]]:
			if Geometry2D.segment_intersects_segment(start, finish, pair[0], pair[1]) != null:
				return false
	return true

func hurt_ally(i: int) -> void:
	if ally_hp[i] <= 0:
		return
	ally_hp[i] -= 1
	if ally_hp[i] == 0:
		squad.defeat(squad.party[i+1])

func damage_rival(rival: Dictionary, amount: int) -> void:
	if rival.hp <= 0:
		return
	rival.hp = maxi(0,rival.hp - amount)
	if rival.hp == 0:
		squad.defeat(rival.id)
		defeats += 1

func strike() -> void:
	if state != "active" or attack_cd > 0 or current.pose_row() >= 0:
		return
	attack_cd = 0.28
	motion.trigger(Motion.Pose.PULSE,aim,0.20)
	var power := 2 if bonus_pulses > 0 else 1
	if bonus_pulses > 0:
		bonus_pulses -= 1
	attack_flash = 0.10
	hit_at = player - Vector2(0, 17)
	hit_end = hit_at + aim * 255.0
	var closest := 265.0
	var scenery: Dictionary = {}
	var scenery_at := player + aim * 255
	for thing in props:
		if thing.hp <= 0:
			continue
		var edge := rect_hit(player,player+aim*255,thing.bounds)
		if player.distance_to(edge) < player.distance_to(scenery_at) and line_clear(player,edge,false):
			scenery_at = edge
			scenery = thing
	if not scenery.is_empty():
		closest = player.distance_to(scenery_at)
	var selected: Dictionary = {}
	for s in sentries:
		if s.hp <= 0:
			continue
		var v: Vector2 = s.position - player
		if v.length() <= 255 and v.length() < closest and aim.dot(v.normalized()) > 0.955 and line_clear(player, s.position):
			closest = v.length()
			selected = s
	if not selected.is_empty():
		hit_end = selected.position - Vector2(0,17)
		damage_rival(selected,power)
		if self.selected == "Kika" and selected.hp > 0:
			for step in range(3):
				selected.position = walk(selected.position,aim*7.0,11.0)
	elif not scenery.is_empty():
		scenery.hp = maxi(0, scenery.hp - power)
		if scenery.hp == 0:
			refresh_nav()
		hit_end = scenery_at - Vector2(0,17)
	elif room.goal == "boss" and phase == "recovery" and boss_hp > 0:
		var v := boss - player
		if v.length() <= 255 and aim.dot(v.normalized()) > 0.955:
			boss_hp = maxi(0,boss_hp - power)
			hit_end = boss - Vector2(0, 25)
			if boss_hp == 0:
				squad.defeat(boss_name)
				unlocked = true
	check_clear()

func tick_boss(dt: float) -> void:
	phase_time -= dt
	if phase == "tracking":
		if boss.distance_to(player) > 177:
			var wanted := boss.direction_to(player)
			var factor := current.factors(boss,wanted,false)
			var desired := wanted*71.0*factor.x
			var velocity: Vector2 = ai_velocity.get("apex",desired)
			var rate := 34.0 if desired.length_squared() < velocity.length_squared() else 30.0
			velocity = desired if factor == Vector2.ONE else velocity.move_toward(desired,rate*CurrentCast.UNITS_PER_METER*factor.y*dt)
			ai_velocity["apex"] = velocity
			boss = walk(boss, velocity*dt, 26)
		if phase_time <= 0:
			target = player
			siege_origin = boss
			if boss_name == "Protocol Siege":
				var headings := boss.direction_to(player)
				target = boss + (headings if headings != Vector2.ZERO else Vector2.LEFT) * 420.0
			phase = "warning"
			displayed_telegraph = ([1.35,1.02,0.8] if boss_name == "Protocol Siege" else [1.18,0.83,0.65])[difficulty]
			phase_time = displayed_telegraph
	elif phase == "warning" and phase_time <= 0:
		phase = "impact"
		phase_time = 0.24
		if boss_hits(player):
			hurt(2)
		if boss_hits(ally):
			hurt_ally(0)
		if boss_hits(ally_two):
			hurt_ally(1)
	elif phase == "impact" and phase_time <= 0:
		phase = "recovery"
		phase_time = [1.9,1.55,1.3][difficulty]
	elif phase == "recovery" and phase_time <= 0:
		phase = "tracking"
		phase_time = 1.15

func boss_hits(at: Vector2) -> bool:
	if boss_name == "Protocol Siege":
		var along := Geometry2D.get_closest_point_to_segment(at,siege_origin,target)
		return along.distance_to(at) <= 31
	return at.distance_to(target) <= 103

func hurt(amount: int = 1) -> void:
	if state != "active" or immune > 0:
		return
	health = maxi(0, health - amount)
	immune = 0.66
	if health == 0:
		squad.defeat(selected)
		state = "down"
		current.reset()

func current_reach(at: Vector2, facing: Vector2) -> float:
	var solids := blockers.duplicate()
	for thing in props:
		if thing.hp > 0:
			solids.append(thing.bounds)
	return CurrentCast.reach(at,facing,floor_area,solids)

func current_placement(point: Vector2) -> Vector2:
	return player + (point-player).limit_length(CurrentCast.PLACEMENT_RANGE)

func current_point() -> Vector2:
	return player + aim * minf(75.0,CurrentCast.PLACEMENT_RANGE) if touch_mode or web_dock else current_hover

func begin_current() -> void:
	if state == "active" and selected == "Kika" and support_cd <= 0 and current.age < 0 and dash_time <= 0:
		current.start_aim()

func commit_current(point: Variant = null) -> void:
	if not current.aiming:
		return
	var at := current_placement(current_point() if point == null else Vector2(point))
	if at != player and not line_clear(player,at):
		current.cancel()
		return
	if current.prepare(at,aim,current_reach(at,aim)):
		player_velocity = Vector2.ZERO

func support() -> void:
	if selected == "Kika":
		if current.aiming:
			current.cancel()
		else:
			begin_current()
		return
	if state != "active" or support_cd > 0:
		return
	support_cd = 4.0
	support_flash = 0.6
	motion.trigger(Motion.Pose.CURRENT,aim,0.30)
	match selected:
		"Rig":
			bonus_pulses = 2
		"Tensile":
			immune = maxf(immune, 1.0)
			for rival in sentries:
				if player.distance_to(rival.position) < 108 and line_clear(player,rival.position):
					damage_rival(rival, 1)
	check_clear()

func dash() -> void:
	if state != "active" or dash_cd > 0 or (current.age >= 0 and not current.pending()):
		return
	if current.aiming or current.pending():
		current.cancel()
	dash_dir = axis()
	if dash_dir == Vector2.ZERO:
		dash_dir = aim
	dash_time = 0.16
	dash_cd = 1.05

func check_clear() -> void:
	if room.goal == "clear" and defeats >= defeat_target:
		unlocked = true
		for s in sentries:
			if s.hp > 0:
				squad.defeat(s.id)
				s.hp = 0

func interact() -> void:
	if state != "active":
		return
	if room.goal == "deliver" and not unlocked:
		if not carrying and player.distance_to(core) <= 51:
			carrying = true
		elif carrying and player.distance_to(socket) <= 53:
			carrying = false
			unlocked = true
	if unlocked and player.distance_to(exit_world) <= 63:
		if index + 1 < rooms.size():
			load_room(index + 1)
			brief_room()
		else:
			state = "complete"

func label(msg: String, p: Vector2, size: int, tint: Color = INK) -> void:
	draw_string(ThemeDB.fallback_font, p, msg, HORIZONTAL_ALIGNMENT_LEFT, -1, size, tint)

func panel(rect: Rect2, background: Color, border: Color) -> void:
	draw_rect(rect, background)
	draw_rect(rect, border, false, 1.5, true)

func ring(p: Vector2, radius: float, color: Color, width: float = 2.0) -> void:
	draw_arc(p, radius, 0.0, TAU, 64, color, width, true)

func diamond(p: Vector2, w: float, h: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p + Vector2(0,-h),p + Vector2(w,0),p + Vector2(0,h),p + Vector2(-w,0)]), color)

func draw_figure(p: Vector2, who: String, tint: Color, large: bool) -> void:
	var size := 1.5 if large else 1.0
	draw_set_transform_matrix(Transform2D(Vector2(size,0),Vector2(0,size),p-camera_offset))
	draw_rect(Rect2(-12, -27, 24, 24), Color("#12232f"))
	diamond(Vector2(0,-17), 21, 24, tint)
	diamond(Vector2(0,-15), 12, 15, Color("#172632"))
	draw_line(Vector2(-12,-4),Vector2(-15,5), tint, 3, true)
	draw_line(Vector2(12,-4),Vector2(15,5), tint, 3, true)
	draw_set_transform(-camera_offset)
	label(who, p + Vector2(-24, -48 * size), 15, tint)

func draw_kika() -> void:
	if not show_atlas or kika_atlas == null or selected != "Kika":
		draw_figure(player, selected.to_upper(), TEAL, false)
		return
	var frame: Vector2i = motion.frame()
	var pose := current.pose_row()
	if pose >= 0:
		var facing := Motion.direction(aim if current.aiming else current.direction,frame.x)
		if current_atlas != null:
			var cell := Vector2(324,288)
			var pivot := Vector2(162,267)
			var scale := 0.445
			draw_texture_rect_region(current_atlas,Rect2(player-pivot*scale,cell*scale),Rect2(Vector2(facing,pose)*cell,cell))
			return
		frame = Vector2i(facing,Motion.Pose.IDLE if pose == 0 else Motion.Pose.CURRENT)
	draw_kika_at(player,frame)

func draw_kika_at(at: Vector2, frame: Vector2i) -> void:
	var cell := Vector2(frame)
	var scale := 0.445
	draw_texture_rect_region(kika_atlas,Rect2(at-ATLAS_PIVOT*scale,ATLAS_CELL*scale),Rect2(cell*ATLAS_CELL,ATLAS_CELL))

func draw_current_lane(at: Vector2, facing: Vector2, reach: float, tint: Color, alpha: float) -> void:
	var side := facing.orthogonal()*CurrentCast.HALF_WIDTH
	var finish := at+facing*reach
	var points := PackedVector2Array([at+side,finish+side,finish-side,at-side,at+side])
	draw_colored_polygon(PackedVector2Array([points[0],points[1],points[2],points[3]]),Color(tint,0.15*alpha))
	draw_polyline(points,Color(tint,0.9*alpha),2.0,true)
	for d in range(28,int(reach)-6,37):
		var head := at+facing*d
		draw_polyline(PackedVector2Array([head-facing*10+side*0.29,head,head-facing*10-side*0.29]),Color(tint,0.82*alpha),2.0,true)

func _draw() -> void:
	draw_rect(Rect2(0,0,1280,720), Color("#101923"))
	if state == "bad data" or rooms.is_empty():
		label("Outliers / Invalid mission data or repeated identity", Vector2(80, 140), 30)
		return
	label("OUTLIERS   /   MISSION PREVIEW", Vector2(74,56), 22, TEAL)
	label("%02d   %s" % [index+1, room.title], Vector2(74,111), 36)
	label("Hold the checkpoint against reserves" if room.goal == "clear" else String(room.brief), Vector2(585,108), 21, MUTED)
	if room.goal == "clear":
		label("%d / %d  DEFEATS" % [mini(defeats,defeat_target),defeat_target], Vector2(1010,57),19, TEAL if unlocked else MUTED)
	draw_set_transform(-camera_offset)
	var world_board := Rect2(BOARD.position,Vector2(floor_area.size.x,BOARD.size.y))
	panel(world_board, Color("#14212d"), Color("#3c596e"))
	draw_rect(floor_area, Color("#162432"))
	draw_line(floor_area.position,Vector2(floor_area.end.x,floor_area.position.y),Color("#3c596e"),1.5,true)
	for x in range(104,int(floor_area.end.x)-4,40):
		for y in range(179,606,40):
			draw_circle(Vector2(x,y), 1.3, Color("#294153"))
	for r in blockers:
		panel(r, Color("#263c4c"), Color("#567588"))
		draw_line(r.position + Vector2(8,7),Vector2(r.end.x-8,r.position.y+7), Color("#7a95a2"), 2)
	for thing in props:
		var r: Rect2 = thing.bounds
		if thing.hp > 0:
			panel(r,Color("#564431"),AMBER)
			label("BREAK  "+"•".repeat(thing.hp),r.position+Vector2(10,25),15,AMBER)
		else:
			draw_rect(r,Color(AMBER,0.15),false,2)
	panel(Rect2(exit_world - Vector2(34,35),Vector2(68,70)), Color("#20374a"), TEAL if unlocked else MUTED)
	label("EXIT" if unlocked else "LOCK", exit_world+Vector2(-19,5), 14, TEAL if unlocked else MUTED)
	if room.goal == "deliver" and not unlocked:
		ring(socket, 30, TEAL, 3)
		label("RELAY",socket+Vector2(-23,-38),14,TEAL)
		diamond(player+Vector2(0,-85) if carrying else core, 13, 15, AMBER)
	for s in sentries:
		if s.hp > 0:
			var at: Vector2 = s.position
			if s.ready:
				var warning: Vector2 = s.lock
				var reach := 62.0 if s.lane == 0 else 44.0
				draw_circle(warning,reach,Color(HOT,0.12),true,-1,true)
				ring(warning,reach,HOT,2.0)
				draw_line(at,warning,Color(HOT,0.75),2.0,true)
			draw_figure(at, String(s.id).to_upper(), HOT, false)
			for i in range(s.hp):
				draw_circle(at+Vector2((i-1)*8,14),2.6, HOT)
	if room.goal == "boss" and not unlocked:
		if phase in ["warning","impact"]:
			if boss_name == "Protocol Siege":
				draw_line(siege_origin,target,Color(HOT,0.48 if phase == "impact" else 0.22),62,true)
				draw_line(siege_origin,target,HOT,3,true)
				var lock_dot := siege_origin.lerp(target,1.0-clampf(phase_time/displayed_telegraph,0,1))
				draw_circle(lock_dot,10,AMBER,true,-1,true)
			else:
				draw_circle(target, 103, Color(HOT, 0.30 if phase == "impact" else 0.12),true,-1,true)
				ring(target, 103, HOT, 3)
				ring(target, 103 * clampf(phase_time / displayed_telegraph,0,1),HOT,2)
		draw_figure(boss, boss_name.to_upper(), AMBER if phase != "recovery" else TEAL, true)
		if phase == "recovery":
			label("OPEN", boss + Vector2(-20,30), 16, TEAL)
		draw_rect(Rect2(boss+Vector2(-40,-86),Vector2(80,5)),Color("#3b2b38"))
		draw_rect(Rect2(boss+Vector2(-40,-86),Vector2(10*boss_hp,5)), HOT)
	for i in range(2):
		if ally_hp[i] <= 0:
			continue
		var at := ally if i == 0 else ally_two
		if squad.party[i+1] == "Kika" and show_atlas and kika_atlas != null:
			ring(at,11,BLUE,2)
			draw_kika_at(at,ally_motion[i].frame())
		else:
			draw_figure(at,squad.party[i+1].to_upper(),BLUE,false)
	if current.aiming:
		var at := current_placement(current_point())
		var reach := current_reach(at,aim)
		if reach > 0.0 and (at == player or line_clear(player,at)):
			draw_current_lane(at,aim,reach,TEAL,0.68)
		else:
			ring(at,CurrentCast.HALF_WIDTH,HOT,2.0)
	elif current.pending() or current.duration > 0:
		draw_current_lane(current.origin,current.direction,current.length,TEAL,0.55 if current.pending() else 1.0)
	if support_flash > 0:
		var glow := clampf(support_flash/0.6,0.0,1.0)
		if selected == "Rig":
			ring(player,21.0+18.0*(1.0-glow),Color(BLUE,glow),3)
		else:
			var reach := 108.0 if selected == "Tensile" else 120.0
			var tint := AMBER if selected == "Tensile" else TEAL
			draw_circle(player,reach,Color(tint,0.10*glow),true,-1,true)
			ring(player,reach,Color(tint,0.83*glow),2.6)
			ring(player,reach*(1.0-glow)*0.9,Color(tint,0.6*glow),1.8)
	draw_circle(player, 14, Color("#0b1720"),true,-1,true)
	ring(player, 11, TEAL, 1.6)
	draw_kika()
	for item in trails:
		var tint: Color = item.color
		draw_line(item.from,item.at,Color(tint,item.life/0.16),3.0,true)
		draw_circle(item.at,4.0,Color(tint,item.life/0.16),true,-1,true)
	if attack_flash > 0:
		var fade := clampf(attack_flash/0.10,0.0,1.0)
		draw_line(hit_at,hit_end,Color(TEAL,0.24*fade),11.0,true)
		draw_line(hit_at,hit_end,Color(INK,0.96*fade),2.7,true)
		draw_circle(hit_end,4.0+5.0*(1.0-fade),Color(TEAL,fade),true,-1,true)
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(0,BOARD.position.y,BOARD.position.x,BOARD.size.y),Color("#101923"))
	draw_rect(Rect2(BOARD.end.x,BOARD.position.y,1280-BOARD.end.x,BOARD.size.y),Color("#101923"))
	draw_rect(BOARD,Color("#3c596e"),false,1.5,true)
	if state == "active" and not web_dock and not touch_mode:
		var cursor := get_global_mouse_position()
		if BOARD.has_point(cursor):
			ring(cursor,5,INK,1.3)
	label(selected.to_upper(), Vector2(74,654), 19, TEAL)
	for i in range(max_health()):
		draw_rect(Rect2(164+i*12,639,9,13), TEAL if i < health else Color("#293c4a"))
	var ability_label := ("2 / Q  CURRENT" if selected == "Kika" else "Q  "+String(PROFILE[selected].label))
	var ability_state := ("AIM / USE" if touch_mode or web_dock else "RELEASE TO CAST") if current.aiming else ("CASTING" if current.pending() else ("READY" if support_cd <= 0 else "%.1fs" % support_cd))
	label(ability_label+"  "+ability_state,Vector2(270,654),16)
	label("SHIFT  DASH "+("READY" if dash_cd <= 0 else "%.1fs" % dash_cd), Vector2(573,654), 17)
	label("WASD  MOVE     CLICK  "+("IMPULSE" if selected == "Kika" else "PULSE")+"     E  INTERACT     R  RETRY", Vector2(74,689), 16, MUTED)
	if unlocked and state == "active":
		label("E   Proceed at exit",Vector2(1000,654),17,TEAL)
	elif room.goal == "deliver" and player.distance_to(socket if carrying else core) <= 55:
		label("E   "+("Insert relay" if carrying else "Take relay"),Vector2(1000,654),17,AMBER)
	if state in ["down","complete"]:
		panel(Rect2(417,284,446,145),Color("#101923"), TEAL if state=="complete" else HOT)
		label("EXTRACTION COMPLETE" if state=="complete" else "SIGNAL LOST",Vector2(449,344),32)
		label("R   Squad selection" if state=="complete" else "R   Retry room",Vector2(449,386),20,MUTED)
	if touch_mode and not web_dock and state == "active":
		ring(STICK,50,TEAL,3)
		draw_circle(STICK+touch_drag.limit_length()*37,20,Color(TEAL,0.36))
		for action in ACTIONS:
			var p: Vector2 = ACTIONS[action]
			draw_circle(p,37,Color("#182935"),true,-1,true)
			ring(p,37,TEAL,2)
			label(String(action).to_upper(),p+Vector2(-26,6),14,TEAL)
	if state in ["select","brief"]:
		draw_rect(Rect2(0,0,1280,720),Color("#101923"))
		panel(SELECT_BOX,Color("#162432"),Color("#43647a"))
		label("OUTLIERS  /  FIELD TRAINING",Vector2(350,180),27,TEAL)
		if state == "select":
			label("Choose a lead. Two distinct allies deploy with you.",Vector2(350,213),19,INK)
			for i in range(3):
				var x := 350+i*194
				panel(Rect2(x,235,180,69),Color("#22394b"),TEAL if selected == Squad.SHOWCASE[i] else MUTED)
				label("%s   %s" % [i+1,Squad.SHOWCASE[i]],Vector2(x+12,266),21)
				label(PROFILE[Squad.SHOWCASE[i]].label,Vector2(x+12,291),14,MUTED)
				panel(Rect2(x,350,180,55),Color("#22394b"),TEAL if difficulty == i else MUTED)
				label(DIFFICULTIES[i],Vector2(x+12,384),21)
			label(PROFILE[selected].hint,Vector2(350,433),19,MUTED)
		else:
			label("%02d / %s" % [index+1,transition_title],Vector2(350,248),30,INK)
			var words := transition_copy.split(" ")
			var line := ""
			var y := 299
			for word in words:
				if (line + word).length() > 52:
					label(line,Vector2(350,y),21,INK)
					y += 30
					line = ""
				line += word+" "
			if line.length() > 0:
				label(line,Vector2(350,y),21,INK)
		panel(Rect2(350,454,568,62),Color("#2b665e"),TEAL)
		label("ENTER  /  DEPLOY" if state == "select" else "ENTER  /  CONTINUE",Vector2(374,493),23)
