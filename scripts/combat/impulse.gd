extends Node2D

const Current := preload("res://scripts/combat/current.gd")
const RANGE := 80.0
const RADIUS := 3.0
const SPEED := 240.0
const BODY_RADIUS := 4.0
var caster: Node2D
var phase := &"idle"
var remaining := 0.0
var direction := Vector2.RIGHT
var shot := Vector2.ZERO
var flight := 0.0
var self_cast := false

func _ready() -> void:
	caster = get_parent()
	top_level = true
	global_transform = Transform2D.IDENTITY
	z_index = 1

func clear() -> void:
	phase = &"idle"
	flight = 0
	queue_redraw()

func cancel() -> bool:
	if phase != &"windup":
		return false
	clear()
	return true

func start(heading: Vector2, assist_self: bool) -> bool:
	if phase != &"idle" or heading.is_zero_approx() or (assist_self and caster.assist_lock > 0):
		return false
	direction = Current.ground(heading).normalized()
	self_cast = assist_self
	phase = &"windup"
	remaining = 0.10
	queue_redraw()
	return true

func tick(delta: float) -> void:
	if flight > 0:
		advance(minf(flight,SPEED * delta))
	if phase == &"idle":
		return
	remaining -= delta
	if remaining > 0.000001:
		return
	match phase:
		&"windup":
			phase = &"commit"
			remaining = 0.10
			if self_cast:
				caster.receive_assist(direction)
			else:
				var socket := caster.get_node_or_null("ImpulseGroundSocket")
				shot = socket.global_position if socket is Node2D else caster.global_position
				flight = RANGE
		&"commit":
			phase = &"recovery"
			remaining = 0.40
		&"recovery":
			phase = &"idle"
	queue_redraw()

# Distances to the first swept contact are in ground units.
static func circle_hit(at: Vector2, axis: Vector2, center: Vector2, radius: float) -> float:
	var offset := at - center
	if offset.length_squared() <= radius * radius:
		return 0
	var along := -offset.dot(axis)
	var across := offset.cross(axis)
	var disc := radius*radius - across*across
	if disc < 0 or along < 0:
		return INF
	return along - sqrt(disc)

static func rect_hit(at: Vector2, axis: Vector2, rect: Rect2) -> float:
	var near := 0.0
	var far := INF
	for i in range(2):
		if absf(axis[i]) < 0.000001:
			if at[i] < rect.position[i] or at[i] > rect.end[i]:
				return INF
		else:
			var first := (rect.position[i]-at[i])/axis[i]
			var last := (rect.end[i]-at[i])/axis[i]
			near = maxf(near,minf(first,last))
			far = minf(far,maxf(first,last))
	return near if near <= far else INF

static func solid_hit(at: Vector2, axis: Vector2, world_rect: Rect2, radius: float) -> float:
	var rect := Rect2(Current.ground(world_rect.position),Current.ground(world_rect.size))
	var result := minf(rect_hit(at,axis,rect.grow_individual(radius,0,radius,0)),
		rect_hit(at,axis,rect.grow_individual(0,radius,0,radius)))
	for corner in [rect.position,rect.end,Vector2(rect.end.x,rect.position.y),Vector2(rect.position.x,rect.end.y)]:
		result = minf(result,circle_hit(at,axis,corner,radius))
	return result

static func border_distance(at: Vector2, axis: Vector2, bounds: Rect2, radius: float) -> float:
	var rect := Rect2(Current.ground(bounds.position),Current.ground(bounds.size)).grow(-radius)
	var distance := INF
	for i in range(2):
		if axis[i] > 0.000001:
			distance = minf(distance,(rect.end[i]-at[i])/axis[i])
		elif axis[i] < -0.000001:
			distance = minf(distance,(rect.position[i]-at[i])/axis[i])
	return maxf(0,distance)

static func displace(actor: Node2D, axis: Vector2, distance: float, solids: Array[Rect2]) -> float:
	var at := Current.ground(actor.global_position)
	var travel := minf(distance,border_distance(at,axis,actor.arena_bounds,BODY_RADIUS))
	for solid in solids:
		travel = minf(travel,solid_hit(at,axis,solid,BODY_RADIUS))
	actor.global_position += Current.screen(axis * travel)
	return travel

func advance(distance: float) -> void:
	var at := Current.ground(shot)
	var nearest := border_distance(at,direction,caster.arena_bounds,RADIUS)
	var target: Node2D
	var breakable: Node2D
	for node in caster.get_parent().get_children():
		var rect: Rect2
		var crate: bool = node.get_script() == Current.CRATE
		if crate and node.alive and not node.is_queued_for_deletion():
			rect = Rect2(node.global_position-Vector2(24,12),Vector2(48,24))
		elif node.has_method("combat_cover_bounds"):
			rect = node.combat_cover_bounds()
		else:
			continue
		var t := solid_hit(at,direction,rect,RADIUS)
		if t < nearest:
			nearest = t
			breakable = node if crate else null
	for node in caster.get_parent().get_children():
		if node == caster or node.is_queued_for_deletion():
			continue
		var ally := node.has_method("receive_assist")
		if ally:
			if not node.accepts_assist() or node.assist_lock > 0:
				continue
		elif not caster.ai_enemies.has(node) or not node.alive:
			continue
		var t := circle_hit(at,direction,Current.ground(node.global_position),RADIUS+BODY_RADIUS)
		if t < nearest:
			nearest = t
			target = node
	if nearest <= distance:
		flight = 0
		if target != null and target.has_method("receive_assist"):
			target.receive_assist(direction)
		elif target != null:
			target.take_damage(6,shot)
			if target.alive:
				displace(target,direction,12,caster.current.blockers())
		elif breakable != null:
			breakable.take_damage(6)
	else:
		shot += Current.screen(direction * distance)
		flight = maxf(0,flight-distance)
	queue_redraw()

func _draw() -> void:
	if flight > 0:
		draw_set_transform(shot,0,Vector2(1,0.5))
		draw_circle(Vector2.ZERO,RADIUS,Color.AQUAMARINE)
