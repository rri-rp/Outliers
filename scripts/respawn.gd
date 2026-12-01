class_name OutliersRespawn
extends RefCounted
## Spawn manager for the enemy pool.
## Rules (Director, Nov 30): a defeated fighter comes back only after a
## delay — never instantly — and there is never two of the same fighter
## at once. Live enemies are capped so four or five fighters are on the
## floor at a time (squad of 3 + live enemies). A different pool member
## may enter at once; the delay applies per fighter, not per slot.

var pool: Array = []
var all_pool: Array = []
var live: Dictionary = {}
var pending: Array = []
var delay: float = 4.0
var max_live: int = 2


func setup(pool_ids: Array, respawn_delay: float, live_cap: int) -> void:
	pool = pool_ids.duplicate()
	all_pool = pool_ids.duplicate()
	pool.shuffle()
	delay = respawn_delay
	max_live = live_cap
	live.clear()
	pending.clear()


func next_spawn_id() -> String:
	if live.size() >= max_live:
		return ""
	while not pool.is_empty():
		var char_id: String = pool.pop_front()
		if not live.has(char_id):
			return char_id
	return ""


func note_defeated(char_id: String) -> void:
	live.erase(char_id)
	pending.append({"id": char_id, "timer": delay})


func note_spawned(char_id: String, node: Node) -> void:
	live[char_id] = node


func tick(delta: float) -> Array:
	var ready: Array = []
	for i in range(pending.size() - 1, -1, -1):
		var entry: Dictionary = pending[i]
		entry["timer"] = float(entry.get("timer", 0.0)) - delta
		if float(entry.get("timer", 0.0)) <= 0.0:
			ready.append(String(entry.get("id", "")))
			pending.remove_at(i)
	for char_id in ready:
		if all_pool.has(char_id) and not pool.has(char_id) and not live.has(char_id):
			pool.append(char_id)
	return ready


func live_count() -> int:
	return live.size()


func is_live(char_id: String) -> bool:
	return live.has(char_id)
