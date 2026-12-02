class_name OutliersActorContract
extends RefCounted
## INTEGRATION-01 shared contract. Owned by Muse (integration);
## changed only by PR to the `integration` branch.
##
## Every actor — human-driven, allied AI, enemy AI, Apex boss —
## is driven through the same input shape and the same action
## lifecycle. Combat (Codex) implements primitives against this
## contract; animation (Specter) maps clips to these state names;
## world/UI (Muse) feeds inputs and reads mission events.
## Kit numbers live in data/*.json profiles, never here.

## Action lifecycle. Preview geometry must equal effect geometry:
## what the windup shows is exactly what COMMIT applies.
enum ActionPhase { IDLE, STARTUP, COMMIT, RECOVERY }

## Animation state names (Specter owns the clips behind these).
const ANIM_IDLE := "idle"
const ANIM_MOVE := "move"
const ANIM_WINDUP := "windup"
const ANIM_COMMIT := "commit"
const ANIM_RECOVERY := "recovery"
const ANIM_HIT := "hit"
const ANIM_DOWN := "down"

## Input actions every actor understands (project.godot InputMap).
## Human actors read these from devices; AI actors synthesize the
## same dictionary shape. A2-A4 are reserved slots: profiles may
## declare them as stubs until their kits land.
const ACTION_MOVE := "move"
const ACTION_DASH := "dash"
const ACTION_BASIC := "attack"
const ACTION_ABILITY_1 := "ability"
const ACTION_ABILITY_2 := "ability_2"
const ACTION_ABILITY_3 := "ability_3"
const ACTION_ABILITY_4 := "ability_4"


static func empty_input() -> Dictionary:
	return {
		"move": Vector2.ZERO,
		"aim": Vector2.RIGHT,
		"dash": false,
		"basic": false,
		"ability_1": false,
		"ability_2": false,
		"ability_3": false,
		"ability_4": false,
	}


static func is_legal_transition(from_phase: int, to_phase: int) -> bool:
	match from_phase:
		ActionPhase.IDLE:
			return to_phase == ActionPhase.STARTUP or to_phase == ActionPhase.IDLE
		ActionPhase.STARTUP:
			# Cancel is legal only before COMMIT (no cooldown spent).
			return to_phase == ActionPhase.COMMIT or to_phase == ActionPhase.IDLE
		ActionPhase.COMMIT:
			return to_phase == ActionPhase.RECOVERY
		ActionPhase.RECOVERY:
			return to_phase == ActionPhase.IDLE
	return false


static func animation_for_phase(phase: int, moving: bool) -> String:
	match phase:
		ActionPhase.STARTUP:
			return ANIM_WINDUP
		ActionPhase.COMMIT:
			return ANIM_COMMIT
		ActionPhase.RECOVERY:
			return ANIM_RECOVERY
		_:
			return ANIM_MOVE if moving else ANIM_IDLE


## Boss eligibility (mission rule, single source of truth):
## the boss never duplicates a squad member, and Protocol Siege
## never bosses a squad fielding Protocol Support (same AI, two
## frames). Falls back to Siege only when the squad holds both
## Fuse and Protocol Support.
static func boss_pool_for(squad_ids: Array, boss_pool: Array) -> Array:
	var eligible: Array = []
	for candidate in boss_pool:
		var bid := String(candidate)
		if squad_ids.has(bid):
			continue
		if bid == "protocol_siege" and squad_ids.has("protocol_support"):
			continue
		eligible.append(bid)
	if eligible.is_empty():
		eligible = ["protocol_siege"]
	return eligible


## Squad legality: exactly squad_size distinct non-Apex fighters.
static func is_legal_squad(squad_ids: Array, squad_size: int, apex_ids: Array) -> bool:
	if squad_ids.size() != squad_size:
		return false
	var seen := {}
	for char_id in squad_ids:
		var cid := String(char_id)
		if seen.has(cid) or apex_ids.has(cid):
			return false
		seen[cid] = true
	return true


## Profile validation against data/profile_schema.json.
## Returns an array of human-readable errors; empty means valid.
static func validate_profile(profile: Dictionary) -> Array:
	var errors: Array = []
	for field in ["id", "name", "hp", "energy_max", "speed", "tier", "basic"]:
		if not profile.has(field):
			errors.append("missing field: " + field)
	if not errors.is_empty():
		return errors
	if float(profile.get("hp", 0.0)) <= 0.0:
		errors.append("hp must be > 0")
	if float(profile.get("speed", 0.0)) <= 0.0:
		errors.append("speed must be > 0")
	if float(profile.get("energy_max", 0.0)) <= 0.0:
		errors.append("energy_max must be > 0")
	var tier := String(profile.get("tier", ""))
	if tier != "Standard" and tier != "Apex":
		errors.append("tier must be Standard or Apex, got: " + tier)
	var basic: Variant = profile.get("basic", {})
	if not basic is Dictionary:
		errors.append("basic must be a dictionary")
	else:
		for field in ["id", "damage", "cooldown_s", "energy_cost"]:
			if not basic.has(field):
				errors.append("basic missing field: " + field)
	for slot in ["signature", "ability_2", "ability_3", "ability_4"]:
		var ability: Variant = profile.get(slot, {})
		if ability is Dictionary and not ability.is_empty():
			for field in ["id", "cooldown_s", "energy_cost"]:
				if not ability.has(field):
					errors.append(slot + " missing field: " + field)
	return errors
