extends RefCounted
## Team-aware Current pilot. Coordinates are world-space; timings are provisional.
const LENGTH := 246.0
const HALF_WIDTH := 32.0
const MIN_LENGTH := 46.0
const WINDUP := 0.30
const RELEASE := 0.12
const FOLLOW := 0.24
const DURATION := 4.0
const COOLDOWN := 8.0

var aiming := false
var windup := 0.0
var duration := 0.0
var origin := Vector2.ZERO
var direction := Vector2.RIGHT
var length := 0.0

func reset() -> void:
	aiming = false
	windup = 0.0
	duration = 0.0

func start_aim() -> void:
	aiming = true

func cancel() -> void:
	aiming = false

func commit(at: Vector2, toward: Vector2, reach: float) -> bool:
	aiming = false
	if toward.length_squared() < 0.001 or reach < MIN_LENGTH:
		return false
	origin = at
	direction = toward.normalized()
	length = minf(reach,LENGTH)
	windup = WINDUP
	duration = 0.0
	return true

func tick(dt: float) -> void:
	if windup > 0:
		windup -= dt
		if windup <= 0:
			duration = maxf(0,DURATION+windup)
			windup = 0
	elif duration > 0:
		duration = maxf(0,duration-dt)

func pose_row() -> int:
	if aiming or windup > 0:
		return 0
	if duration > DURATION-RELEASE:
		return 1
	if duration > DURATION-RELEASE-FOLLOW:
		return 2
	return -1

func multiplier(at: Vector2, velocity: Vector2, friendly: bool) -> float:
	if duration <= 0 or velocity.length_squared() < 0.001:
		return 1.0
	var offset := at-origin
	var along := offset.dot(direction)
	if along < 0 or along > length or absf(offset.dot(direction.orthogonal())) > HALF_WIDTH:
		return 1.0
	var projection := velocity.normalized().dot(direction)
	if friendly and projection > 0.25:
		return 1.25
	if not friendly and projection < -0.25:
		return 0.70
	return 1.0
