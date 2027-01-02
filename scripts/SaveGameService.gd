class_name SaveGameService
extends RefCounted

const SAVE_PATH: String = "user://galt_valley_save.json"
const SAVE_VERSION: int = 1
const LEGACY_NPC_IDS := {
	"fishery_mara": "fishery_local_steward",
	"fishery_torin": "fishery_local_labor",
	"forest_irela": "forest_local_steward",
	"forest_dax": "forest_local_growth",
	"mine_oren": "mine_local_technocrat",
	"mine_jett": "mine_local_growth",
	"civic_lyra": "civic_mayor",
	"civic_anders": "civic_planner",
}

# ctx keys expected: year, season, chapter_flags, pending_chapter_start,
# charter_income_multiplier, last_event, prev (Dictionary of the prev_* scalars),
# sliders (Dictionary of slider values), models (Dictionary of model instances).
static func build_save_dict(ctx: Dictionary) -> Dictionary:
	var models: Dictionary = ctx["models"]
	return {
		"version": SAVE_VERSION,
		"year": ctx["year"],
		"season": ctx["season"],
		"chapter_flags": (ctx["chapter_flags"] as Dictionary).duplicate(true),
		"pending_chapter_start": ctx["pending_chapter_start"],
		"charter_income_multiplier": ctx["charter_income_multiplier"],
		"last_event": (ctx["last_event"] as Dictionary).duplicate(true),
		"prev": ctx["prev"],
		"sliders": ctx["sliders"],
		"models": {
			"fishery": models["fishery"].serialize(),
			"farm": models["farm"].serialize(),
			"forest": models["forest"].serialize(),
			"mine": models["mine"].serialize(),
			"trust": models["trust"].serialize(),
			"satisfaction": models["satisfaction"].serialize(),
			"savings": models["savings"].serialize(),
			"surplus_allocation": models["surplus_allocation"].serialize(),
			"hotel": models["hotel"].serialize(),
			"public_works": models["public_works"].serialize(),
			"random_events": models["random_events"].serialize(),
			"market": models["market"].serialize(),
			"npc": models["npc"].serialize(),
			"composition": models["composition"].serialize(),
			"chapter": models["chapter"].serialize(),
		},
	}

static func save_to_disk(ctx: Dictionary) -> bool:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(build_save_dict(ctx), "\t"))
	f.close()
	return true

# Mutates each model in place via its own deserialize(). `parsed` is a
# top-level save dict (as produced by build_save_dict / read from disk).
static func apply_models(parsed: Dictionary, models: Dictionary) -> void:
	var m: Dictionary = _migrate_npc_ids(parsed.get("models", {}))
	models["fishery"].deserialize(m.get("fishery", {}))
	models["farm"].deserialize(m.get("farm", {}))
	models["forest"].deserialize(m.get("forest", {}))
	models["mine"].deserialize(m.get("mine", {}))
	models["trust"].deserialize(m.get("trust", {}))
	models["satisfaction"].deserialize(m.get("satisfaction", {}))
	models["savings"].deserialize(m.get("savings", {}))
	models["surplus_allocation"].deserialize(m.get("surplus_allocation", {}))
	models["hotel"].deserialize(m.get("hotel", {}))
	models["public_works"].deserialize(m.get("public_works", {}))
	models["random_events"].deserialize(m.get("random_events", {}))
	models["market"].deserialize(m.get("market", {}))
	models["npc"].deserialize(m.get("npc", {}))
	models["composition"].deserialize(m.get("composition", {}))
	models["chapter"].deserialize(m.get("chapter", {}))


# Keep version-1 saves loadable after the approved role-ID migration. Work on a
# copy so callers can still inspect the original parsed save if needed.
static func _migrate_npc_ids(raw_models: Dictionary) -> Dictionary:
	var m: Dictionary = raw_models.duplicate(true)
	var npc_data: Dictionary = m.get("npc", {})
	for old_id in LEGACY_NPC_IDS:
		if npc_data.has(old_id):
			var new_id: String = LEGACY_NPC_IDS[old_id]
			if not npc_data.has(new_id):
				npc_data[new_id] = npc_data[old_id]
			npc_data.erase(old_id)
	m["npc"] = npc_data
	var composition_data: Dictionary = m.get("composition", {})
	var occupants: Dictionary = composition_data.get("occupants", {})
	for committee_id in occupants:
		var seats: Dictionary = occupants[committee_id]
		for seat_id in seats:
			if LEGACY_NPC_IDS.has(seats[seat_id]):
				seats[seat_id] = LEGACY_NPC_IDS[seats[seat_id]]
	composition_data["occupants"] = occupants
	m["composition"] = composition_data
	var chapter_data: Dictionary = m.get("chapter", {})
	var visited: Dictionary = chapter_data.get("npcs_visited", {})
	for old_id in LEGACY_NPC_IDS:
		if visited.has(old_id):
			visited[LEGACY_NPC_IDS[old_id]] = true
			visited.erase(old_id)
	chapter_data["npcs_visited"] = visited
	m["chapter"] = chapter_data
	return m

# Returns {} on failure (missing file, corrupt JSON, or version mismatch),
# otherwise the parsed top-level save dict. Does not mutate models — call
# apply_models() with the result.
static func read_and_validate() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return {}
	var text := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	if int(parsed.get("version", 0)) != SAVE_VERSION:
		return {}
	return parsed
