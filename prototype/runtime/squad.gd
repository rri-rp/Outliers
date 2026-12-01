extends RefCounted
## Independent mission roster and bounded respawn state (not final balance).
const STANDARDS := ["Kika", "Rig", "Tensile", "Saturn", "Hertz", "Rook", "Bastion", "Grit", "Protocol Support"]
const APEX := ["Fuse", "Protocol Siege"]
const SHOWCASE := ["Kika", "Rig", "Tensile"]
const PARTY_SIZE := 3
const ACTIVE_LIMIT := 5
const RETURN_DELAY := 6.0

var party: Array[String] = []
var reserve: Array[String] = []
var active: Dictionary = {}
var down: Dictionary = {}

static func identity(name_value: String) -> String:
	var key := name_value.strip_edges().to_lower()
	return "protocol" if key.begins_with("protocol ") else key

func start(player: String, boss: String, boss_room: bool) -> bool:
	party.clear()
	reserve.clear()
	active.clear()
	down.clear()
	if not SHOWCASE.has(player) or not APEX.has(boss):
		return false
	party.append(player)
	for unit: String in ["Rig","Tensile","Kika","Rook"]:
		if party.size() < PARTY_SIZE and not party.has(unit):
			party.append(unit)
	for unit: String in STANDARDS:
		if not party.has(unit):
			reserve.append(unit)
	for unit in party:
		if not add(unit):
			return false
	if boss_room:
		return add(boss)
	return true

func add(unit: String) -> bool:
	var key := identity(unit)
	if (not STANDARDS.has(unit) and not APEX.has(unit)) or active.size() >= ACTIVE_LIMIT or active.has(key) or down.has(key):
		return false
	active[key] = unit
	return true

func defeat(unit: String, delay: float = RETURN_DELAY) -> bool:
	var key := identity(unit)
	if active.get(key, "") != unit:
		return false
	active.erase(key)
	down[key] = maxf(delay, 0.01)
	return true

func tick(dt: float) -> void:
	for key in down.keys():
		var left: float = down[key] - dt
		if left <= 0.0:
			down.erase(key)
		else:
			down[key] = left
