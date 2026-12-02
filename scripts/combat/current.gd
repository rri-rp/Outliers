extends Node2D
## All distances are measured on the ground plane, at ten units per meter.
const ACTION := &"CHR-002-ACT-CURRENT"
const SLOTS := [&"basic", &"A1", &"A2", &"A3", &"A4"]
const HALF_WIDTH := 12.5
const LENGTH := 100.0
const CRATE := preload("res://scripts/destructible.gd")
var phase := &"idle"
var remaining := 0.0
var cooldown := 0.0
var lifetime := 0.0
var locked_origin := Vector2.ZERO
var arrow := Vector2.RIGHT
var footprint := PackedVector2Array()
var caster: Node2D

static func ground(v: Vector2) -> Vector2:
	return Vector2(v.x, v.y * 2.0)

static func screen(v: Vector2) -> Vector2:
	return Vector2(v.x, v.y * 0.5)

func _ready() -> void:
	caster = get_parent()
	top_level = true
	global_transform = Transform2D.IDENTITY
	z_index = 1
	add_to_group(&"current_lanes")

func clear() -> void:
	phase = &"idle"
	remaining = 0
	cooldown = 0
	lifetime = 0
	footprint.clear()
	queue_redraw()

func cancel() -> bool:
	if phase != &"aim" and phase != &"windup":
		return false
	phase = &"idle"
	footprint.clear()
	queue_redraw()
	return true

func blockers() -> Array[Rect2]:
	var result: Array[Rect2] = []
	for node in caster.get_parent().get_children():
		if node.get_script() == CRATE and node.alive and not node.is_queued_for_deletion():
			result.append(Rect2(node.global_position - Vector2(24,12), Vector2(48,24)))
		elif node.has_method("combat_cover_bounds"):
			result.append(node.combat_cover_bounds())
	return result

func preview(point: Vector2, heading: Vector2) -> void:
	footprint.clear()
	queue_redraw()
	arrow = ground(heading).normalized()
	if arrow == Vector2.ZERO:
		return
	var center := caster.global_position
	var origin := center + screen(ground(point-center).limit_length(60))
	var side := screen(arrow.orthogonal() * HALF_WIDTH)
	var forward := screen(arrow * LENGTH)
	var a := origin - side
	var b := origin + side
	var bounds: Rect2 = caster.arena_bounds
	if not bounds.has_point(a) or not bounds.has_point(b):
		return
	var shape := PackedVector2Array([a,b,b+forward,a+forward])
	var length_ratio := 1.0
	for start in [a,b]:
		for axis in range(2):
			if forward[axis] > 0:
				length_ratio = minf(length_ratio,(bounds.end[axis]-start[axis])/forward[axis])
			elif forward[axis] < 0:
				length_ratio = minf(length_ratio,(bounds.position[axis]-start[axis])/forward[axis])
	for rect in blockers():
		var corners := PackedVector2Array([rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)])
		if rect.has_point(center) or rect.has_point(origin):
			return
		for i in range(4):
			if Geometry2D.segment_intersects_segment(center,origin,corners[i],corners[(i+1)%4]) != null:
				return
		for overlap in Geometry2D.intersect_polygons(shape,corners):
			for p in overlap:
				length_ratio = minf(length_ratio,ground(p-origin).dot(arrow)/LENGTH)
	if length_ratio > 0.001:
		footprint = PackedVector2Array([a,b,b+forward*length_ratio,a+forward*length_ratio])

func request(point: Vector2, heading: Vector2, confirm: bool) -> bool:
	if cooldown > 0 or phase not in [&"idle",&"aim"]:
		return false
	phase = &"aim"
	preview(point,heading)
	if confirm:
		if footprint.is_empty():
			cancel()
			return false
		locked_origin = (footprint[0]+footprint[1])*0.5
		phase = &"windup"
		remaining = 0.45
	return true

func tick(delta: float) -> void:
	cooldown = maxf(0,cooldown-delta)
	if lifetime > 0:
		lifetime = maxf(0,lifetime-delta)
		if lifetime < 0.000001:
			lifetime = 0
			footprint.clear()
			queue_redraw()
	if phase in [&"windup",&"commit",&"recovery"]:
		remaining -= delta
		if remaining < 0.000001:
			match phase:
				&"windup":
					var prepared := footprint.duplicate()
					preview(locked_origin,screen(arrow))
					if footprint.size() != 4 or not footprint[2].is_equal_approx(prepared[2]) or not footprint[0].is_equal_approx(prepared[0]):
						cancel()
						return
					phase = &"commit"
					cooldown = 12
					lifetime = 6
					remaining = 0.10
					queue_redraw()
				&"commit":
					phase = &"recovery"
					remaining = 0.45
				&"recovery":
					phase = &"idle"

static func factors(actor: Node2D, heading: Vector2, ally: bool) -> Vector2:
	for lane in actor.get_tree().get_nodes_in_group(&"current_lanes"):
		if lane.lifetime <= 0 or lane.caster.hp <= 0 or not lane.caster.enabled or lane.caster.get_parent() != actor.get_parent():
			continue
		if not Geometry2D.is_point_in_polygon(actor.global_position,lane.footprint):
			continue
		var dot := ground(heading).normalized().dot(lane.arrow)
		if ally and dot > 0.1:
			return Vector2(1.25,1.40)
		if not ally and dot < -0.1:
			return Vector2(0.70,0.60)
	return Vector2.ONE

static func steer(previous: Vector2, desired: Vector2, modifiers: Vector2, delta: float) -> Vector2:
	var target := ground(desired) * modifiers.x
	var velocity := ground(previous)
	var rate := 340.0 if velocity.length_squared() > target.length_squared() else 300.0
	return screen(velocity.move_toward(target,rate * modifiers.y * delta))

func _draw() -> void:
	if footprint.size() != 4:
		return
	draw_colored_polygon(footprint, Color(0.1,0.8,0.78,0.32 if lifetime > 0 else 0.16))
	draw_polyline(PackedVector2Array([footprint[0],footprint[1],footprint[2],footprint[3],footprint[0]]),Color.TURQUOISE,1)
	var start := (footprint[0]+footprint[1])*0.5
	var end := (footprint[2]+footprint[3])*0.5
	var tip := start.lerp(end,0.7)
	draw_line(start.lerp(end,0.3),tip,Color.TURQUOISE,2)
	var wing := (footprint[1]-footprint[0])*0.15
	for sign_value in [-1,1]:
		draw_line(tip,start.lerp(end,0.52)+wing*float(sign_value),Color.TURQUOISE,2)
