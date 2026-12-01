extends RefCounted
## Logical facing is in screen space; sheet frames are separately authored, never mirrored.
enum Facing { EAST, SOUTH, WEST, NORTH }
enum Pose { IDLE, STRIDE_A, STRIDE_B, PULSE, CURRENT }

var facing := Facing.SOUTH
var cast_facing := Facing.SOUTH
var cast_pose := Pose.IDLE
var hold := 0.0
var distance := 0.0
var moving := false

static func direction(v: Vector2, fallback: int) -> int:
	if v.length_squared() < 0.0001:
		return fallback
	if absf(v.x) >= absf(v.y):
		return Facing.EAST if v.x > 0.0 else Facing.WEST
	return Facing.SOUTH if v.y > 0.0 else Facing.NORTH

func reset() -> void:
	facing = Facing.SOUTH
	cast_facing = facing
	cast_pose = Pose.IDLE
	hold = 0.0
	distance = 0.0
	moving = false

func advance(displacement: Vector2, dt: float) -> void:
	hold = maxf(0.0,hold-dt)
	moving = displacement.length_squared() > 0.0025
	if moving:
		facing = direction(displacement,facing)
		distance += displacement.length()
	else:
		distance = 0.0

func trigger(pose: int, vector: Vector2, timing: float) -> void:
	cast_facing = direction(vector,facing)
	cast_pose = pose
	hold = timing

func frame() -> Vector2i:
	if hold > 0.0:
		return Vector2i(cast_facing,cast_pose)
	if not moving:
		return Vector2i(facing,Pose.IDLE)
	# Distance driven: no cycling in place on solid terrain. Guard pose bridges stride extremes.
	var sequence := [Pose.STRIDE_A,Pose.IDLE,Pose.STRIDE_B,Pose.IDLE]
	return Vector2i(facing,sequence[int(distance / 15.0) % 4])
