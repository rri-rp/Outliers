class_name OutliersRoster
extends RefCounted
## Loads data/roster.json (RESPARK ELEVEN).
## Squad = player + 2 allies, all non-Apex. Enemy pool = the 6 remaining
## non-Apex characters. Boss pool = the 2 Apex characters.

var characters: Array = []
var by_id: Dictionary = {}
var training_kit: Dictionary = {}


func load_roster() -> bool:
	var text := FileAccess.get_file_as_string("res://data/roster.json")
	if text.is_empty():
		push_error("OUTLIERS: roster.json missing")
		return false
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		push_error("OUTLIERS: roster.json did not parse")
		return false
	characters = parsed.get("characters", [])
	training_kit = parsed.get("training_kit", {})
	for c in characters:
		if c is Dictionary:
			by_id[c.get("id", "")] = c
	return true


func get_character(char_id: String) -> Dictionary:
	var c: Variant = by_id.get(char_id, {})
	return c if c is Dictionary else {}


func non_apex_ids() -> Array:
	var out: Array = []
	for c in characters:
		if c is Dictionary and c.get("tier", "") != "Apex":
			out.append(c.get("id", ""))
	return out


func apex_ids() -> Array:
	var out: Array = []
	for c in characters:
		if c is Dictionary and c.get("tier", "") == "Apex":
			out.append(c.get("id", ""))
	return out


func enemy_pool_for(squad: Array) -> Array:
	var pool: Array = []
	for char_id in non_apex_ids():
		if not squad.has(char_id):
			pool.append(char_id)
	return pool


func display_name(char_id: String) -> String:
	return String(get_character(char_id).get("name", char_id))


func kit_for(char_id: String) -> Dictionary:
	# Full kit when the character has a data file; otherwise the
	# training-kit stand-in (kit_final=false in roster.json).
	var c := get_character(char_id)
	if bool(c.get("kit_final", false)):
		var kit_file := String(c.get("kit_file", ""))
		if not kit_file.is_empty():
			var text := FileAccess.get_file_as_string("res://data/" + kit_file)
			var parsed: Variant = JSON.parse_string(text)
			if parsed is Dictionary:
				return parsed
	var kit: Dictionary = {
		"id": char_id,
		"name": display_name(char_id),
		"hp": 100.0,
		"energy_max": 100.0,
		"energy_regen_per_sec": 12.0,
		"speed": 170.0,
		"class": String(c.get("class", "")),
		"tier": String(c.get("tier", "Standard")),
		"basic": training_kit.get("basic", {}),
		"signature": training_kit.get("signature", {}),
	}
	return kit
