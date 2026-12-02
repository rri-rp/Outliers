extends Node2D
## Native cutout proof. No production characters, external assets, or plugins.
signal cast_committed
const COMMIT := 0.32
const CAST_END := 0.72
const FACES := ["Front", "Right", "Back", "Left"]
const JOINTS := ["Hip", "Torso", "Head", "UpperArmL", "ForearmL", "UpperArmR", "ForearmR", "ThighL", "ShinL", "ThighR", "ShinR"]
const BG := Color("#101924")
const EDGE := Color("#354f61")
const WHITE := Color("#f1f5fb")
const MUTED := Color("#9db2c2")
const TEAL := Color("#7ce0cb")
const AMBER := Color("#ffc27a")
const PROFILES := [
	{"name":"Scout fixture", "width":35.0, "stature":1.0, "cloth":Color("#387e7d")},
	{"name":"Brawler fixture", "width":54.0, "stature":1.14, "cloth":Color("#6978a7")}
]
var gait := 0.0
var lift := 0.0
var body_bob := 0.0
var cast_pose := 0.0
var active_face := 0
var profile := 0
var walk_mode := true
var cast_at := -1.0
var committed := false
var flashes := 0
var flash := 0.0
var actors: Array[Dictionary] = []
var player_anim: AnimationPlayer

func _ready() -> void:
	for name_ in FACES:
		var found := {}
		for joint in JOINTS:
			var node := Node2D.new()
			node.name = joint
			var parent := "Hip"
			if joint.begins_with("Forearm"): parent = "UpperArm" + joint.right(1)
			elif joint.begins_with("Shin"): parent = "Thigh" + joint.right(1)
			elif joint == "Head" or joint.begins_with("UpperArm"): parent = "Torso"
			if joint == "Hip": add_child(node)
			else: found[parent].add_child(node)
			found[joint] = node
		actors.append(found)
	player_anim = AnimationPlayer.new()
	add_child(player_anim)
	var library := AnimationLibrary.new()
	library.add_animation("idle", clip(1.4,true, {"body_bob":[[0,0],[0.7,1.5],[1.4,0]], "gait":[[0,0]], "lift":[[0,0]], "cast_pose":[[0,0]]}))
	library.add_animation("walk", clip(0.68,true, {"gait":[[0,-1],[0.17,0],[0.34,1],[0.51,0],[0.68,-1]], "lift":[[0,0],[0.17,1],[0.34,0],[0.51,-1],[0.68,0]], "body_bob":[[0,0],[0.17,-3],[0.34,0],[0.51,-3],[0.68,0]], "cast_pose":[[0,0]]}))
	library.add_animation("cast", clip(CAST_END,false, {"body_bob":[[0,0],[0.20,4],[COMMIT,-4],[CAST_END,0]], "gait":[[0,0]], "lift":[[0,0]], "cast_pose":[[0,0],[0.18,-0.55],[COMMIT,1],[0.40,0.90],[CAST_END,0]]}))
	player_anim.add_animation_library("",library)
	player_anim.play("walk")
	pose()

func clip(duration: float, repeat: bool, properties: Dictionary) -> Animation:
	var result := Animation.new()
	result.length = duration
	result.loop_mode = Animation.LOOP_LINEAR if repeat else Animation.LOOP_NONE
	for property in properties:
		var idx := result.add_track(Animation.TYPE_VALUE)
		result.track_set_path(idx,NodePath(".:" + String(property)))
		for key in properties[property]:
			result.track_insert_key(idx,float(key[0]),float(key[1]))
	return result

func request_cast() -> void:
	if cast_at >= 0.0: return
	cast_at = 0.0
	committed = false
	player_anim.play("cast",0.0)

func tick_cast(dt: float) -> void:
	flash = maxf(0.0, flash-dt)
	if cast_at < 0.0: return
	cast_at += dt
	if cast_at + 0.00001 >= COMMIT and not committed:
		committed = true
		flashes += 1
		flash = 0.25
		cast_committed.emit()
	if cast_at + 0.00001 >= CAST_END:
		cast_at = -1.0
		player_anim.play("walk" if walk_mode else "idle",0.12)

func set_walk(next: bool) -> void:
	walk_mode = next
	if cast_at < 0: player_anim.play("walk" if walk_mode else "idle",0.12)

func _physics_process(dt: float) -> void:
	tick_cast(dt)
	pose()
	queue_redraw()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	match event.physical_keycode:
		KEY_1: active_face = 0
		KEY_2: active_face = 1
		KEY_3: active_face = 2
		KEY_4: active_face = 3
		KEY_TAB: profile = 1-profile
		KEY_W: set_walk(not walk_mode)
		KEY_SPACE: request_cast()

func pose() -> void:
	var body: Dictionary = PROFILES[profile]
	for i in range(actors.size()):
		var rig: Dictionary = actors[i]
		var side := i == 1 or i == 3
		var projection: float = [0.75,1.0,-0.75,-1.0][i]
		var anatomical_left: float = [1.0,0.55,-1.0,-0.55][i]
		var w := float(body.width) * (0.68 if side else 1.0)
		var s := float(body.stature)
		rig.Hip.position = Vector2(137+i*229, 385-60*s+body_bob)
		rig.Torso.position = Vector2.ZERO
		rig.Torso.rotation = (gait*0.035+cast_pose*0.08)*projection
		rig.Head.position = Vector2(5.0*projection if side else 0.0,-68*s)
		for name_ in ["L","R"]:
			var limb: float = -1.0 if name_ == "L" else 1.0
			var offset := anatomical_left * -limb
			var shoulder: Node2D = rig["UpperArm"+name_]
			var elbow: Node2D = rig["Forearm"+name_]
			var thigh: Node2D = rig["Thigh"+name_]
			var knee: Node2D = rig["Shin"+name_]
			shoulder.position = Vector2(w*offset*0.66,-45*s-(4 if side and offset<0 else 0))
			shoulder.rotation = (gait * 0.36 * limb - cast_pose*(1.24 if name_=="R" else 0.33)) * projection
			elbow.position = Vector2(0,26*s)
			elbow.rotation = (-0.18 - maxf(cast_pose,0)*0.35)*projection
			thigh.position = Vector2(w*offset*0.33,0)
			thigh.rotation = (-gait*0.40*limb)*projection
			knee.position = Vector2(0,28*s)
			knee.rotation = (0.18+maxf(0,lift*limb)*0.55)*projection

func text_at(value: String, point: Vector2, size: int, ink: Color = WHITE) -> void:
	draw_string(ThemeDB.fallback_font,point,value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,ink)

func segment(from: Vector2, to: Vector2, width: float, paint: Color) -> void:
	draw_line(from,to,BG,width+3,true)
	draw_line(from,to,paint,width,true)
	draw_circle(from,width*0.50,paint,true,-1,true)
	draw_circle(to,width*0.49,paint,true,-1,true)

func limb(rig: Dictionary, prefix: String, suffix: String, width: float, scale_: float, color: Color) -> void:
	var start: Node2D = rig[prefix+suffix]
	var joint: Node2D = rig[("Forearm" if prefix=="UpperArm" else "Shin")+suffix]
	var tip := joint.to_global(Vector2(0,(22 if prefix=="UpperArm" else 23)*scale_))
	segment(start.global_position,joint.global_position,width,color)
	segment(joint.global_position,tip,width*0.75,color.darkened(0.12))
	if prefix=="UpperArm":
		draw_circle(tip,7.3*scale_,AMBER if suffix=="L" else WHITE,true,-1,true)

func _draw() -> void:
	draw_rect(Rect2(0,0,960,570),BG)
	text_at("OUTLIERS / ENGINE LAB",Vector2(26,40),18,TEAL)
	text_at("Four views. One set of motion clips.",Vector2(24,86),35)
	text_at(String(PROFILES[profile].name).to_upper()+"  /  "+("CAST" if cast_at>=0 else ("WALK" if walk_mode else "IDLE")),Vector2(26,115),17,MUTED)
	for i in range(actors.size()):
		var x := 24+i*229
		var box := Rect2(x,144,218,294)
		draw_rect(box,Color("#172532"))
		draw_rect(box,TEAL if i==active_face else EDGE,false,2)
		text_at("%d   %s" % [i+1,FACES[i]],Vector2(x+16,177),19,TEAL if i==active_face else WHITE)
		draw_line(Vector2(x+16,385),Vector2(x+201,385),EDGE,1,true)
		var body: Dictionary = PROFILES[profile]
		var rig: Dictionary = actors[i]
		var s := float(body.stature)
		var w := float(body.width) * (0.68 if i in [1,3] else 1.0)
		var cloth: Color = body.cloth
		var far := "L" if i in [0,1] else "R"
		var near := "R" if far=="L" else "L"
		limb(rig,"Thigh",far,13*s,s,cloth.darkened(0.35))
		limb(rig,"UpperArm",far,12*s,s,cloth.darkened(0.30))
		limb(rig,"Thigh",near,13*s,s,cloth)
		var torso: Node2D = rig.Torso
		var body_corner := PackedVector2Array()
		for pos in [Vector2(-w*.44,4),Vector2(-w*.63,-51*s),Vector2(w*.63,-51*s),Vector2(w*.44,4)]:
			body_corner.append(torso.to_global(pos))
		draw_colored_polygon(body_corner,cloth)
		if i == 2: draw_arc(torso.to_global(Vector2(0,-24*s)),9,0,TAU,20,TEAL,2,true)
		else: draw_line(torso.to_global(Vector2(-w*.33,-32*s)),torso.to_global(Vector2(w*.33,-32*s)),TEAL,2,true)
		draw_circle(rig.Head.global_position,15*s,cloth.lightened(.24),true,-1,true)
		if i!=2:
			var look: Vector2 = rig.Head.global_position + Vector2([0,8,0,-8][i],0)*s
			draw_line(look+Vector2(-5,0)*s,look+Vector2(5,0)*s,WHITE,2,true)
		limb(rig,"UpperArm",near,12*s,s,cloth.lightened(.12))
		if flash>0:
			var hand: Node2D = rig.ForearmR
			draw_arc(hand.to_global(Vector2(0,22*s)),13+(0.25-flash)*70,0,TAU,24,Color(TEAL,flash/0.25),3,true)
		text_at("LEFT HAND  /  GOLD",Vector2(x+16,420),13,MUTED)
	text_at("1–4   focus view      W   walk / idle      SPACE   cast      TAB   swap body",Vector2(25,479),18,WHITE)
	text_at("Same clip bank on both bodies. Placeholder art. No Blender or paid tooling.",Vector2(25,515),17,MUTED)
