class_name ChapterModel
extends RefCounted

# Spine: shared state + dispatch. Per-chapter constants, _evaluate_*/_ui_state_*/_outcome_*
# logic live in scripts/chapters/Ch0FarmSolvency.gd ... Ch4TownCharter.gd (Roadmap Phase 3
# Session 3B, 2026-09). Thresholds reused across two or more chapter modules live in
# scripts/chapters/ChapterThresholds.gd (Ch1/Ch2/Ch3/Ch4 preload it directly — not through
# this spine — to avoid a circular preload with CHAPTER_MODULES below).
#
# NOTE: every cross-file reference here uses CHAPTER_MODULES / explicit preloads rather than
# a chapter's bare class_name (e.g. `Ch0FarmSolvency`). Godot's global class-name cache is
# populated by the editor; running headless via `--script` without ever having opened the
# editor on these files leaves that cache empty, and a bare class-name reference then fails
# at runtime ("Identifier ... not declared in the current scope") even though the same file
# compiles fine in-editor. Preload-based references don't depend on that cache.
const CHAPTER_MODULES := {
	"farm_solvency": preload("res://scripts/chapters/Ch0FarmSolvency.gd"),
	"emergency_caretaker": preload("res://scripts/chapters/Ch1EmergencyCaretaker.gd"),
	"mine_reopening": preload("res://scripts/chapters/Ch2MineReopening.gd"),
	"hotel_resort": preload("res://scripts/chapters/Ch3HotelResort.gd"),
	"town_charter": preload("res://scripts/chapters/Ch4TownCharter.gd"),
}

var current_chapter_id: String = ""
var status: String = "inactive"
var elapsed_seasons: int = 0
var deadline_seasons: int = 0
var initial_local_committee_seats: int = 0
var flags: Dictionary = {}
var event_counts: Dictionary = {"visits": 0, "appointments": 0, "investments_purchased": 0, "public_works_purchased": 0}
var npcs_visited: Dictionary = {}  # set of npc_id strings (value = true)
var last_evaluation: Dictionary = {}
var last_snapshot: Dictionary = {}
var last_outcome: Dictionary = {}
var telemetry_log: Array = []

const TELEMETRY_PATH: String = "user://chapter_telemetry.ndjson"


func start_chapter(chapter_id: String, snapshot: Dictionary, carry_flags: Dictionary = {}) -> void:
	current_chapter_id = chapter_id
	status = "active"
	elapsed_seasons = 0
	deadline_seasons = _chapter_deadline(chapter_id)
	initial_local_committee_seats = int(snapshot.get("local_committee_seats", 0))
	# Prior chapters' outcome flags (main.gd's chapter_flags) so descriptions can branch on history.
	flags = carry_flags.duplicate(true)
	event_counts = {"visits": 0, "appointments": 0, "investments_purchased": 0, "public_works_purchased": 0}
	npcs_visited = {}
	last_snapshot = snapshot.duplicate(true)
	last_outcome = {}
	last_evaluation = _evaluate(snapshot, false)


func _chapter_deadline(chapter_id: String) -> int:
	match chapter_id:
		"farm_solvency": return CHAPTER_MODULES["farm_solvency"].CH0_DEADLINE_SEASONS
		"emergency_caretaker": return CHAPTER_MODULES["emergency_caretaker"].CHAPTER_1_DEADLINE_SEASONS
		"mine_reopening": return CHAPTER_MODULES["mine_reopening"].CH2_DEADLINE_SEASONS
		"hotel_resort": return CHAPTER_MODULES["hotel_resort"].CH3_DEADLINE_SEASONS
		"town_charter": return CHAPTER_MODULES["town_charter"].CH4_DEADLINE_SEASONS
		_: return CHAPTER_MODULES["emergency_caretaker"].CHAPTER_1_DEADLINE_SEASONS


func is_active() -> bool:
	return status == "active"


func record_event(event_type: String, payload: Dictionary = {}) -> void:
	if not is_active():
		return
	match event_type:
		"visit":
			event_counts["visits"] = int(event_counts["visits"]) + 1
			var npc_id: String = String(payload.get("npc_id", ""))
			if npc_id != "":
				npcs_visited[npc_id] = true
		"appointment": event_counts["appointments"] = int(event_counts["appointments"]) + 1
		"investment_purchased": event_counts["investments_purchased"] = int(event_counts["investments_purchased"]) + 1
		"public_work_purchased": event_counts["public_works_purchased"] = int(event_counts["public_works_purchased"]) + 1


func _evaluate(snapshot: Dictionary, deadline_reached: bool) -> Dictionary:
	var module = CHAPTER_MODULES.get(current_chapter_id, CHAPTER_MODULES["emergency_caretaker"])
	return module.evaluate(self, snapshot, deadline_reached)


func on_season_end(snapshot: Dictionary) -> Dictionary:
	if not is_active():
		return {"chapter_finished": false, "outcome": "none", "trust_delta": 0.0, "message": "", "flags": {}, "evaluation": last_evaluation, "chapter_id": current_chapter_id}
	elapsed_seasons += 1
	last_snapshot = snapshot.duplicate(true)
	var deadline_reached: bool = elapsed_seasons >= deadline_seasons
	last_evaluation = _evaluate(snapshot, deadline_reached)
	var outcome: Dictionary = {}
	if deadline_reached:
		outcome = _outcome_from_eval(last_evaluation, current_chapter_id)
		status = String(outcome["outcome"])
		for k in outcome["flags"]:
			flags[k] = outcome["flags"][k]
		last_outcome = outcome.duplicate(true)
	var entry: Dictionary = {
		"chapter": current_chapter_id,
		"elapsed_seasons": elapsed_seasons,
		"deadline_seasons": deadline_seasons,
		"trust": snapshot.get("trust", 0.0),
		"reserve_fund": snapshot.get("reserve_fund", 0.0),
		"fishery_satisfaction": snapshot.get("fishery_satisfaction", 0.0),
		"forest_satisfaction": snapshot.get("forest_satisfaction", 0.0),
		"mine_satisfaction": snapshot.get("mine_satisfaction", 0.0),
		"fish_stock": snapshot.get("fish_stock", 0.0),
		"forest_health": snapshot.get("forest_health", 0.0),
		"local_committee_seats": snapshot.get("local_committee_seats", 0),
		"farm_savings": snapshot.get("farm_savings", 0.0),
		"soil_fertility": snapshot.get("soil_fertility", 0.0),
		"mine_open": snapshot.get("mine_open", false),
		"repair_progress": snapshot.get("repair_progress", 0.0),
		"mine_capacity": snapshot.get("mine_capacity", 0.0),
		"visits": event_counts["visits"],
		"appointments": event_counts["appointments"],
		"investments_purchased": event_counts["investments_purchased"],
		"public_works_purchased": event_counts["public_works_purchased"],
		"distinct_npcs_visited": npcs_visited.size(),
		"mayor_visited": npcs_visited.has(CHAPTER_MODULES["farm_solvency"].CH0_MAYOR_NPC_ID),
		"outcome": status,
	}
	telemetry_log.append(entry)
	print("[CHAPTER_TELEMETRY] ", JSON.stringify(entry))
	_append_telemetry_line(entry)
	if not deadline_reached:
		return {"chapter_finished": false, "outcome": "none", "trust_delta": 0.0, "message": "", "flags": {}, "evaluation": last_evaluation, "chapter_id": current_chapter_id}
	outcome["chapter_finished"] = true
	outcome["evaluation"] = last_evaluation
	outcome["chapter_id"] = current_chapter_id
	return outcome


func _append_telemetry_line(entry: Dictionary) -> void:
	var f: FileAccess
	if FileAccess.file_exists(TELEMETRY_PATH):
		f = FileAccess.open(TELEMETRY_PATH, FileAccess.READ_WRITE)
		if f == null:
			return
		f.seek_end()
	else:
		f = FileAccess.open(TELEMETRY_PATH, FileAccess.WRITE)
		if f == null:
			return
	f.store_line(JSON.stringify(entry))
	f.close()


func get_ui_state() -> Dictionary:
	var module = CHAPTER_MODULES.get(current_chapter_id, CHAPTER_MODULES["emergency_caretaker"])
	return module.ui_state(self)


func _local_seats_gained(snapshot: Dictionary) -> int:
	return int(snapshot.get("local_committee_seats", 0)) - initial_local_committee_seats


func _obj_status(value: float, target: float, warn: float, deadline_reached: bool) -> String:
	if value >= target:
		return "complete"
	if deadline_reached:
		return "failed"
	if value < warn:
		return "warning"
	return "incomplete"


func _outcome_from_eval(eval: Dictionary, chapter_id: String) -> Dictionary:
	var module = CHAPTER_MODULES.get(chapter_id, CHAPTER_MODULES["emergency_caretaker"])
	return module.outcome(eval)


func serialize() -> Dictionary:
	return {
		"current_chapter_id": current_chapter_id,
		"status": status,
		"elapsed_seasons": elapsed_seasons,
		"deadline_seasons": deadline_seasons,
		"initial_local_committee_seats": initial_local_committee_seats,
		"flags": flags.duplicate(true),
		"event_counts": event_counts.duplicate(true),
		"npcs_visited": npcs_visited.duplicate(true),
		"last_evaluation": last_evaluation.duplicate(true),
		"last_snapshot": last_snapshot.duplicate(true),
		"last_outcome": last_outcome.duplicate(true),
		"telemetry_log": telemetry_log.duplicate(true),
	}


func deserialize(data: Dictionary) -> void:
	current_chapter_id = String(data.get("current_chapter_id", current_chapter_id))
	status = String(data.get("status", status))
	elapsed_seasons = int(data.get("elapsed_seasons", elapsed_seasons))
	deadline_seasons = int(data.get("deadline_seasons", deadline_seasons))
	initial_local_committee_seats = int(data.get("initial_local_committee_seats", initial_local_committee_seats))
	flags = (data.get("flags", {})).duplicate(true)
	npcs_visited = (data.get("npcs_visited", {})).duplicate(true)
	last_evaluation = (data.get("last_evaluation", {})).duplicate(true)
	last_snapshot = (data.get("last_snapshot", {})).duplicate(true)
	last_outcome = (data.get("last_outcome", {})).duplicate(true)
	telemetry_log = (data.get("telemetry_log", [])).duplicate(true)
	var ec: Dictionary = data.get("event_counts", {})
	event_counts = {
		"visits": int(ec.get("visits", 0)),
		"appointments": int(ec.get("appointments", 0)),
		"investments_purchased": int(ec.get("investments_purchased", 0)),
		"public_works_purchased": int(ec.get("public_works_purchased", 0)),
	}
