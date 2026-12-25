class_name NPCModel
extends RefCounted

const AFFECTION_PER_VISIT: float = 5.0

var npcs: Dictionary = {}


func _init() -> void:
	for entry in _ROSTER:
		var npc: Dictionary = entry.duplicate(true)
		npc["affection"] = 0.0
		npc["current_seat_id"] = null
		npcs[npc["id"]] = npc


func apply_visit(npc_id: String) -> float:
	if not npcs.has(npc_id):
		return 0.0
	var npc: Dictionary = npcs[npc_id]
	if not bool(npc.get("affection_enabled", false)):
		return 0.0
	var before: float = float(npc["affection"])
	npc["affection"] = clampf(before + AFFECTION_PER_VISIT, 0.0, 100.0)
	return float(npc["affection"]) - before


func apply_affection_delta(npc_id: String, delta: float) -> float:
	if not npcs.has(npc_id):
		return 0.0
	var npc: Dictionary = npcs[npc_id]
	if not bool(npc.get("affection_enabled", false)):
		return 0.0
	var before: float = float(npc["affection"])
	npc["affection"] = clampf(before + delta, 0.0, 100.0)
	return float(npc["affection"]) - before


func get_affection(npc_id: String) -> float:
	if not npcs.has(npc_id):
		return 0.0
	return float(npcs[npc_id].get("affection", 0.0))


func get_npc(npc_id: String) -> Dictionary:
	return npcs.get(npc_id, {})


func set_seat(npc_id: String, seat_id) -> void:
	if npcs.has(npc_id):
		npcs[npc_id]["current_seat_id"] = seat_id


func list_locals() -> Array:
	return _filter("npc_type", "local")


func list_caretakers() -> Array:
	return _filter("npc_type", "caretaker")


func list_by_committee(committee_id: String) -> Array:
	var out: Array = []
	for id in npcs:
		var npc: Dictionary = npcs[id]
		if committee_id in npc.get("eligible_committees", []):
			out.append(npc)
	return out


func is_local(npc_id: String) -> bool:
	return get_npc(npc_id).get("npc_type", "") == "local"


func is_caretaker(npc_id: String) -> bool:
	return get_npc(npc_id).get("npc_type", "") == "caretaker"


func _filter(key: String, value) -> Array:
	var out: Array = []
	for id in npcs:
		if npcs[id].get(key, null) == value:
			out.append(npcs[id])
	return out


func serialize() -> Dictionary:
	# Compact: only the mutable per-NPC fields (roster data is rebuilt by _init).
	var out: Dictionary = {}
	for id in npcs:
		out[id] = {"affection": float(npcs[id].get("affection", 0.0)),
			"current_seat_id": npcs[id].get("current_seat_id", null)}
	return out


func deserialize(data: Dictionary) -> void:
	for id in data:
		if npcs.has(id):
			npcs[id]["affection"] = float(data[id].get("affection", 0.0))
			npcs[id]["current_seat_id"] = data[id].get("current_seat_id", null)


# Approved roster: 9 caretakers, 6 sector locals, 2 civic locals, and 1 developer.
const _ROSTER: Array = [
	# Fishery caretakers
	{"id": "fishery_caretaker_chair", "display_name": "Walter Aitken", "npc_type": "caretaker", "sector_affiliation": "fishery", "affection_enabled": false, "eligible_committees": ["fishery"], "traits": ["distant_caretaker", "mandate_fulfiller"], "policy_tendency": "Production mandate"},
	{"id": "fishery_caretaker_a", "display_name": "Patricia Rusk", "npc_type": "caretaker", "sector_affiliation": "fishery", "affection_enabled": false, "eligible_committees": ["fishery"], "traits": ["distant_caretaker", "mandate_fulfiller"], "policy_tendency": "Production mandate"},
	{"id": "fishery_caretaker_b", "display_name": "Morris Byers", "npc_type": "caretaker", "sector_affiliation": "fishery", "affection_enabled": false, "eligible_committees": ["fishery"], "traits": ["distant_caretaker", "mandate_fulfiller"], "policy_tendency": "Production mandate"},
	# Fishery locals
	{"id": "fishery_local_steward", "display_name": "Clara Voss", "npc_type": "local", "sector_affiliation": "fishery", "affection_enabled": true, "eligible_committees": ["fishery"], "traits": ["local_steward"], "policy_tendency": "Conservation-minded"},
	{"id": "fishery_local_labor", "display_name": "Elias “Eli” Navarro", "npc_type": "local", "sector_affiliation": "fishery", "affection_enabled": true, "eligible_committees": ["fishery"], "traits": ["working_families_advocate"], "policy_tendency": "Worker-focused"},
	# Forest caretakers
	{"id": "forest_caretaker_chair", "display_name": "Arthur Beckett", "npc_type": "caretaker", "sector_affiliation": "forest", "affection_enabled": false, "eligible_committees": ["forest"], "traits": ["distant_caretaker", "mandate_fulfiller"], "policy_tendency": "Production mandate"},
	{"id": "forest_caretaker_a", "display_name": "Lena Knudsen", "npc_type": "caretaker", "sector_affiliation": "forest", "affection_enabled": false, "eligible_committees": ["forest"], "traits": ["distant_caretaker", "mandate_fulfiller"], "policy_tendency": "Production mandate"},
	{"id": "forest_caretaker_b", "display_name": "Frank Dalcourt", "npc_type": "caretaker", "sector_affiliation": "forest", "affection_enabled": false, "eligible_committees": ["forest"], "traits": ["distant_caretaker", "mandate_fulfiller"], "policy_tendency": "Production mandate"},
	# Forest locals
	{"id": "forest_local_steward", "display_name": "Mabel Sorensen", "npc_type": "local", "sector_affiliation": "forest", "affection_enabled": true, "eligible_committees": ["forest"], "traits": ["local_steward"], "policy_tendency": "Conservation-minded"},
	{"id": "forest_local_growth", "display_name": "Roy Booker", "npc_type": "local", "sector_affiliation": "forest", "affection_enabled": true, "eligible_committees": ["forest"], "traits": ["growth_booster"], "policy_tendency": "Pro-growth"},
	# Mine caretakers
	{"id": "mine_caretaker_chair", "display_name": "Cecil Rourke", "npc_type": "caretaker", "sector_affiliation": "mine", "affection_enabled": false, "eligible_committees": ["mine"], "traits": ["distant_caretaker", "mandate_fulfiller"], "policy_tendency": "Production mandate"},
	{"id": "mine_caretaker_a", "display_name": "Samuel Ortiz", "npc_type": "caretaker", "sector_affiliation": "mine", "affection_enabled": false, "eligible_committees": ["mine"], "traits": ["distant_caretaker", "mandate_fulfiller"], "policy_tendency": "Production mandate"},
	{"id": "mine_caretaker_b", "display_name": "Helen Armitage", "npc_type": "caretaker", "sector_affiliation": "mine", "affection_enabled": false, "eligible_committees": ["mine"], "traits": ["distant_caretaker", "mandate_fulfiller"], "policy_tendency": "Production mandate"},
	# Mine locals
	{"id": "mine_local_technocrat", "display_name": "Josephine “Jo” Bell", "npc_type": "local", "sector_affiliation": "mine", "affection_enabled": true, "eligible_committees": ["mine"], "traits": ["technocrat"], "policy_tendency": "Pragmatic"},
	{"id": "mine_local_growth", "display_name": "William “Bill” Kovac", "npc_type": "local", "sector_affiliation": "mine", "affection_enabled": true, "eligible_committees": ["mine"], "traits": ["growth_booster"], "policy_tendency": "Pro-growth"},
	# Civic locals (eligible for any committee chair after home rule)
	{"id": "civic_mayor", "display_name": "Mayor Ruth Calder", "npc_type": "local", "sector_affiliation": "civic", "affection_enabled": true, "eligible_committees": ["fishery", "forest", "mine"], "traits": ["community_organizer"], "policy_tendency": "Civic-minded", "is_mayor": true},
	{"id": "civic_planner", "display_name": "Bruce Sutter", "npc_type": "local", "sector_affiliation": "civic", "affection_enabled": true, "eligible_committees": ["fishery", "forest", "mine"], "traits": ["technocrat"], "policy_tendency": "Pragmatic"},
	# Vivian is present in save state but has no committee or current visit-menu path.
	{"id": "tourism_developer", "display_name": "Vivian Mercer", "npc_type": "developer", "sector_affiliation": "tourism", "affection_enabled": true, "eligible_committees": [], "traits": [], "policy_tendency": "Reform-minded"},
]
