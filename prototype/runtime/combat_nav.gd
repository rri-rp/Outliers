extends RefCounted
## Ground navigation. Rebuild only when room geometry or a destructible changes.
const CELL := 24
const PAD := 14.0
var grid := AStarGrid2D.new()
var safe := Rect2()
var walls: Array[Rect2] = []

func configure(floor_area: Rect2, obstacles: Array[Rect2]) -> void:
	safe = floor_area.grow(-PAD)
	walls.clear()
	for r in obstacles:
		walls.append(r.grow(PAD))
	grid.region = Rect2i(Vector2i(floor(safe.position.x/CELL),floor(safe.position.y/CELL)), Vector2i(ceil(safe.size.x/CELL)+2,ceil(safe.size.y/CELL)+2))
	grid.cell_size = Vector2(CELL,CELL)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for x in range(grid.region.position.x,grid.region.end.x):
		for y in range(grid.region.position.y,grid.region.end.y):
			var id := Vector2i(x,y)
			var point := Vector2(id)*CELL
			grid.set_point_solid(id,not safe.has_point(point) or solid(point))

func solid(p: Vector2) -> bool:
	for wall in walls:
		if wall.has_point(p):
			return true
	return false

func segment_ok(from: Vector2, to: Vector2) -> bool:
	var count := maxi(1,ceili(from.distance_to(to)/8.0))
	for n in range(1,count+1):
		if solid(from.lerp(to,float(n)/count)):
			return false
	return true

func nearest_cell(p: Vector2) -> Vector2i:
	var candidate := Vector2i((p/CELL).round())
	if grid.is_in_boundsv(candidate) and not grid.is_point_solid(candidate):
		return candidate
	var best := Vector2i(-1,-1)
	var nearest := INF
	for x in range(candidate.x-3,candidate.x+4):
		for y in range(candidate.y-3,candidate.y+4):
			var i := Vector2i(x,y)
			if not grid.is_in_boundsv(i) or grid.is_point_solid(i):
				continue
			var d := (Vector2(i)*CELL).distance_squared_to(p)
			if d < nearest:
				nearest = d
				best = i
	return best

func next_point(from: Vector2, toward: Vector2) -> Vector2:
	var to := toward.clamp(safe.position,safe.end)
	if segment_ok(from,to):
		return to
	var a := nearest_cell(from)
	var b := nearest_cell(to)
	if a.x == -1 or b.x == -1 or a == b:
		return from
	var path := grid.get_point_path(a,b,true)
	if path.size() < 2:
		return from
	return path[1] if segment_ok(from,path[1]) else path[0]
