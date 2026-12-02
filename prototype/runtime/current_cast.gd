extends RefCounted
## Isolated Kika review candidate. One footprint governs preview, VFX and movement.
const UNITS_PER_METER := 25.0
const LENGTH := 10.0 * UNITS_PER_METER
const HALF_WIDTH := 1.25 * UNITS_PER_METER
const PLACEMENT_RANGE := 6.0 * UNITS_PER_METER
const WINDUP := 0.45
const RELEASE := 0.10
const FINISH := 1.0
const DURATION := 6.0
const COOLDOWN := 12.0
const EPS := 0.00001
var aiming := false
var age := -1.0
var duration := 0.0
var origin := Vector2.ZERO
var direction := Vector2.RIGHT
var length := 0.0

func reset() -> void:
	aiming = false
	age = -1.0
	duration = 0.0
	length = 0.0

func start_aim() -> void:
	aiming = true

func cancel() -> void:
	aiming = false
	if pending():
		age = -1.0

func pending() -> bool:
	return age >= 0.0 and age < WINDUP - EPS

func planted() -> bool:
	return age >= 0.0 and age < WINDUP + RELEASE - EPS

func prepare(at: Vector2, toward: Vector2, reach: float) -> bool:
	aiming = false
	if age >= 0.0 or toward.length_squared() < EPS or reach <= EPS:
		return false
	origin = at
	direction = toward.normalized()
	length = reach
	age = 0.0
	return true

func tick(dt: float, legal_length: float) -> bool:
	duration = maxf(0.0,duration-dt)
	if duration < EPS:
		duration = 0.0
	if age < 0.0:
		return false
	var was_pending := pending()
	age += dt
	var released := was_pending and not pending()
	if released:
		if legal_length <= EPS:
			age = -1.0
			length = 0.0
			return false
		length = legal_length
		duration = DURATION
	if age >= FINISH-EPS:
		age = -1.0
	return released

func pose_row() -> int:
	if aiming or pending():
		return 0
	if planted():
		return 1
	return 2 if age >= 0.0 else -1

func factors(at: Vector2, wanted: Vector2, friendly: bool) -> Vector2:
	if duration <= 0.0 or wanted.length_squared() < EPS:
		return Vector2.ONE
	var offset := at-origin
	var along := offset.dot(direction)
	if along < 0.0 or along > length or absf(offset.dot(direction.orthogonal())) > HALF_WIDTH:
		return Vector2.ONE
	var alignment := wanted.normalized().dot(direction)
	if friendly and alignment > 0.1:
		return Vector2(1.25,1.40)
	if not friendly and alignment < -0.1:
		return Vector2(0.70,0.60)
	return Vector2.ONE

static func rect_poly(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([rect.position, Vector2(rect.end.x,rect.position.y), rect.end,Vector2(rect.position.x,rect.end.y)])

static func reach(at: Vector2, facing: Vector2, floor_rect: Rect2, solid: Array[Rect2]) -> float:
	if not floor_rect.has_point(at) or facing.length_squared() < EPS:
		return 0.0
	var forward := facing.normalized()
	var side := forward.orthogonal()*HALF_WIDTH
	var max_length := LENGTH
	# A full-width lane ends at the first cover intersection, including thin off-center cover.
	for start: Vector2 in [at+side,at-side]:
		if not floor_rect.has_point(start):
			return 0.0
		if absf(forward.x) > EPS:
			max_length = minf(max_length, ((floor_rect.end.x if forward.x > 0 else floor_rect.position.x)-start.x)/forward.x)
		if absf(forward.y) > EPS:
			max_length = minf(max_length, ((floor_rect.end.y if forward.y > 0 else floor_rect.position.y)-start.y)/forward.y)
	if max_length <= EPS:
		return 0.0
	var finish := at + forward * max_length
	var band := PackedVector2Array([at+side,finish+side,finish-side,at-side])
	for rect in solid:
		for polygon in Geometry2D.intersect_polygons(band, rect_poly(rect)):
			for point in polygon:
				max_length = minf(max_length,(point-at).dot(forward)-0.02)
	return maxf(0.0,max_length)
