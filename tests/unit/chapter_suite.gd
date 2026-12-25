extends RefCounted

const ChapterModelScript = preload("res://scripts/ChapterModel.gd")
const TELEMETRY_PATH := "user://chapter_telemetry.ndjson"


func run(h) -> Dictionary:
	h.begin("chapter")
	_reset_telemetry()
	# Ch1 scenarios
	_run_ch1_failure(h)
	_run_ch1_partial(h)
	_run_ch1_success(h)
	# Ch0 scenarios
	_run_ch0_success(h)
	_run_ch0_partial(h)
	_run_ch0_failure_debt(h)
	_run_ch0_failure_no_mayor(h)
	# Chained transition
	_run_chained(h)
	# Telemetry file assertions (must run before the boundary scenarios below add more lines)
	_assert_telemetry(h)
	# Balance pass (2026-06): mine exemption, satisfaction floor boundary, softened Ch0 optionals.
	_run_ch1_mine_exempt(h)
	_run_ch1_floor_boundary(h)
	_run_ch0_optional_boundary(h)
	# Ch2 "The Company's Deadline" scenarios
	_run_ch2_success(h)
	_run_ch2_partial_shaky(h)
	_run_ch2_partial_scaled(h)
	_run_ch2_failure(h)
	_run_ch2_repair_boundary(h)
	_run_ch2_carry_flags(h)
	_run_chained_ch1_ch2(h)
	# Ch3 "The Eco-Resort" scenarios
	_run_ch3_success(h)
	_run_ch3_partial_shaky(h)
	_run_ch3_partial_scaled(h)
	_run_ch3_failure(h)
	_run_ch3_construction_boundary(h)
	_run_ch3_env_boundary(h)
	_run_ch3_carry_flags(h)
	_run_chained_ch2_ch3(h)
	# Ch4 "The Town Charter" (terminal capstone) scenarios
	_run_ch4_success(h)
	_run_ch4_partial(h)
	_run_ch4_failure(h)
	_run_ch4_stability_boundary(h)
	_run_ch4_sat_floor(h)
	_run_ch4_carry_flags(h)
	_run_chained_ch3_ch4(h)
	return h.end()


func _reset_telemetry() -> void:
	if FileAccess.file_exists(TELEMETRY_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TELEMETRY_PATH))
		if FileAccess.file_exists(TELEMETRY_PATH):
			var f := FileAccess.open(TELEMETRY_PATH, FileAccess.WRITE)
			if f != null:
				f.close()


func _make_snapshot(trust: float, sat: float, fish: float, forest: float, seats: int) -> Dictionary:
	return {
		"trust": trust,
		"reserve_fund": 5.0,
		"fishery_satisfaction": sat,
		"forest_satisfaction": sat,
		"mine_satisfaction": sat,
		"fish_stock": fish,
		"forest_health": forest,
		"local_committee_seats": seats,
		"fishery_rep_affection": 0.0,
		"forest_rep_affection": 0.0,
		"mine_rep_affection": 0.0,
		"mayor_affection": 0.0,
		"investments_purchased": 0,
		"public_works_purchased": 0,
		"farm_savings": 0.0,
		"soil_fertility": 50.0,
	}


func _ch0_snapshot(farm_savings: float, soil: float) -> Dictionary:
	return {
		"trust": 0.0, "reserve_fund": 5.0,
		"fishery_satisfaction": 0.0, "forest_satisfaction": 0.0, "mine_satisfaction": 0.0,
		"fish_stock": 50.0, "forest_health": 50.0,
		"local_committee_seats": 0,
		"fishery_rep_affection": 0.0, "forest_rep_affection": 0.0, "mine_rep_affection": 0.0, "mayor_affection": 0.0,
		"investments_purchased": 0, "public_works_purchased": 0,
		"farm_savings": farm_savings, "soil_fertility": soil,
	}


func _run_ch1(h, label: String, build_snap: Callable, expected_outcome: String, expected_delta: float) -> void:
	var ch = ChapterModelScript.new()
	ch.start_chapter("emergency_caretaker", _make_snapshot(0.0, 0.0, 50.0, 50.0, 0))
	var final_result: Dictionary = {}
	for season in range(1, 11):
		var snap: Dictionary = build_snap.call(season)
		final_result = ch.on_season_end(snap)
	h.assert_true(label + " chapter_finished", bool(final_result.get("chapter_finished", false)))
	h.assert_eq(label + " outcome", expected_outcome, String(final_result.get("outcome", "")))
	h.assert_close(label + " trust_delta", expected_delta, float(final_result.get("trust_delta", 0.0)))
	var ui: Dictionary = ch.get_ui_state()
	h.assert_eq(label + " ui status", expected_outcome, String(ui.get("status", "")))
	var sum: Dictionary = ui.get("outcome_summary", {})
	h.assert_false(label + " outcome_summary populated", sum.is_empty())
	h.assert_close(label + " summary trust_delta_applied", expected_delta, float(sum.get("trust_delta_applied", 0.0)))


func _run_ch1_failure(h) -> void:
	_run_ch1(h, "ch1.failure", func(_s): return _make_snapshot(0.0, 0.0, 10.0, 10.0, 0), "failure", -8.0)


func _run_ch1_partial(h) -> void:
	_run_ch1(h, "ch1.partial", func(_s): return _make_snapshot(18.0, 25.0, 25.0, 25.0, 1), "partial", -2.0)


func _run_ch1_success(h) -> void:
	_run_ch1(h, "ch1.success", func(_s): return _make_snapshot(50.0, 40.0, 60.0, 60.0, 1), "success", 5.0)


func _drive_ch0(h, label: String, savings_path: Array, soil_path: Array, visit_events: Array, expected_outcome: String, expected_delta: float) -> Dictionary:
	var ch = ChapterModelScript.new()
	ch.start_chapter("farm_solvency", _ch0_snapshot(-40.0, 10.0))
	var final_result: Dictionary = {}
	for s in range(4):
		for ev in visit_events:
			if int(ev.get("season", -1)) == s + 1:
				ch.record_event("visit", {"npc_id": String(ev.get("npc_id", ""))})
		final_result = ch.on_season_end(_ch0_snapshot(float(savings_path[s]), float(soil_path[s])))
	h.assert_true(label + " chapter_finished", bool(final_result.get("chapter_finished", false)))
	h.assert_eq(label + " outcome", expected_outcome, String(final_result.get("outcome", "")))
	h.assert_close(label + " trust_delta", expected_delta, float(final_result.get("trust_delta", 0.0)))
	h.assert_eq(label + " chapter_id", "farm_solvency", String(final_result.get("chapter_id", "")))
	var ui: Dictionary = ch.get_ui_state()
	h.assert_eq(label + " ui title", "Chapter 0: The Mayor's Request", String(ui.get("title", "")))
	h.assert_eq(label + " ui status", expected_outcome, String(ui.get("status", "")))
	var sum: Dictionary = ui.get("outcome_summary", {})
	h.assert_false(label + " outcome_summary populated", sum.is_empty())
	return final_result


func _run_ch0_success(h) -> void:
	var res = _drive_ch0(h, "ch0.success",
		[-30.0, -10.0, 10.0, 25.0], [15.0, 25.0, 35.0, 40.0],
		[{"season": 1, "npc_id": "civic_mayor"}, {"season": 2, "npc_id": "fishery_local_steward"}, {"season": 3, "npc_id": "forest_local_steward"}],
		"success", 3.0)
	h.assert_true("ch0.success flag farm_saved_clean", bool(res.get("flags", {}).get("farm_saved_clean", false)))


func _run_ch0_partial(h) -> void:
	var res = _drive_ch0(h, "ch0.partial",
		[-30.0, -15.0, -5.0, 5.0], [10.0, 12.0, 15.0, 18.0],
		[{"season": 2, "npc_id": "civic_mayor"}],
		"partial", 0.0)
	h.assert_true("ch0.partial flag farm_saved", bool(res.get("flags", {}).get("farm_saved", false)))
	h.assert_false("ch0.partial NOT farm_saved_clean", bool(res.get("flags", {}).get("farm_saved_clean", false)))


func _run_ch0_failure_debt(h) -> void:
	var res = _drive_ch0(h, "ch0.failure_debt",
		[-40.0, -45.0, -50.0, -10.0], [10.0, 12.0, 14.0, 16.0],
		[{"season": 1, "npc_id": "civic_mayor"}],
		"failure", -3.0)
	h.assert_true("ch0.failure_debt flag mayor_disappointed", bool(res.get("flags", {}).get("mayor_disappointed", false)))


func _run_ch0_failure_no_mayor(h) -> void:
	var res = _drive_ch0(h, "ch0.failure_no_mayor",
		[-20.0, -5.0, 10.0, 30.0], [20.0, 30.0, 35.0, 40.0],
		[{"season": 2, "npc_id": "fishery_local_steward"}, {"season": 3, "npc_id": "forest_local_steward"}],
		"failure", -3.0)
	h.assert_true("ch0.failure_no_mayor flag mayor_disappointed", bool(res.get("flags", {}).get("mayor_disappointed", false)))


func _run_chained(h) -> void:
	var ch = ChapterModelScript.new()
	ch.start_chapter("farm_solvency", _ch0_snapshot(-40.0, 10.0))
	ch.record_event("visit", {"npc_id": "civic_mayor"})
	ch.record_event("visit", {"npc_id": "fishery_local_steward"})
	ch.record_event("visit", {"npc_id": "forest_local_steward"})
	var ch0_final: Dictionary = {}
	var savings_path := [-30.0, -10.0, 10.0, 25.0]
	var soil_path := [15.0, 25.0, 35.0, 40.0]
	for s in range(4):
		ch0_final = ch.on_season_end(_ch0_snapshot(float(savings_path[s]), float(soil_path[s])))
	h.assert_eq("chain ch0 outcome success", "success", String(ch0_final.get("outcome", "")))
	h.assert_eq("chain ch0 chapter_id in result", "farm_solvency", String(ch0_final.get("chapter_id", "")))
	ch.start_chapter("emergency_caretaker", _make_snapshot(0.0, 0.0, 50.0, 50.0, 0))
	h.assert_true("chain ch1 active after restart", ch.is_active())
	h.assert_eq("chain ch1 id", "emergency_caretaker", ch.current_chapter_id)
	h.assert_eq("chain ch1 elapsed reset", 0, ch.elapsed_seasons)
	h.assert_eq("chain ch1 deadline 10", 10, ch.deadline_seasons)
	h.assert_eq("chain ch1 event_counts reset", 0, int(ch.event_counts.get("visits", -1)))
	h.assert_eq("chain ch1 npcs_visited reset", 0, ch.npcs_visited.size())
	var ch1_final: Dictionary = {}
	for season in range(1, 11):
		ch1_final = ch.on_season_end(_make_snapshot(50.0, 40.0, 60.0, 60.0, 1))
	h.assert_eq("chain ch1 outcome success", "success", String(ch1_final.get("outcome", "")))


func _make_snapshot_full(trust: float, fsat: float, fosat: float, msat: float, fish: float, forest: float, seats: int, mine_open: bool) -> Dictionary:
	return {
		"trust": trust, "reserve_fund": 5.0,
		"fishery_satisfaction": fsat, "forest_satisfaction": fosat, "mine_satisfaction": msat,
		"fish_stock": fish, "forest_health": forest, "mine_open": mine_open,
		"local_committee_seats": seats,
		"fishery_rep_affection": 0.0, "forest_rep_affection": 0.0, "mine_rep_affection": 0.0, "mayor_affection": 0.0,
		"investments_purchased": 0, "public_works_purchased": 0,
		"farm_savings": 0.0, "soil_fertility": 50.0,
	}


func _drive_ch1_full(h, label: String, snap: Dictionary, expected_outcome: String) -> void:
	var ch = ChapterModelScript.new()
	ch.start_chapter("emergency_caretaker", _make_snapshot(0.0, 0.0, 50.0, 50.0, 0))
	var final_result: Dictionary = {}
	for season in range(1, 11):
		final_result = ch.on_season_end(snap)
	h.assert_eq(label + " outcome", expected_outcome, String(final_result.get("outcome", "")))


func _run_ch1_mine_exempt(h) -> void:
	# Mine closed + mine_sat 0: should still SUCCEED because the closed mine is exempt from
	# the stability floor (other five checks pass: trust>=25, fishery/forest sat>=14, stocks>=20).
	_drive_ch1_full(h, "ch1.mine_exempt_closed",
		_make_snapshot_full(30.0, 14.0, 14.0, 0.0, 30.0, 30.0, 1, false), "success")
	# Same snapshot but mine OPEN: the zero mine_sat now counts, dropping it to partial.
	_drive_ch1_full(h, "ch1.mine_open_counts",
		_make_snapshot_full(30.0, 14.0, 14.0, 0.0, 30.0, 30.0, 1, true), "partial")


func _run_ch1_floor_boundary(h) -> void:
	# Satisfaction floor is 14: exactly 14 passes (success), 13 fails the sat checks (partial).
	_drive_ch1_full(h, "ch1.floor_at_14",
		_make_snapshot_full(30.0, 14.0, 14.0, 14.0, 30.0, 30.0, 1, false), "success")
	_drive_ch1_full(h, "ch1.floor_below_14",
		_make_snapshot_full(30.0, 13.0, 13.0, 13.0, 30.0, 30.0, 1, false), "partial")


func _run_ch0_optional_boundary(h) -> void:
	# Softened Ch0 success optionals: cushion>=15, soil>=18, >=1 other-local visit. Hitting all
	# three exactly should earn success.
	_drive_ch0(h, "ch0.optional_boundary",
		[-30.0, -10.0, 5.0, 15.0], [12.0, 14.0, 16.0, 18.0],
		[{"season": 1, "npc_id": "civic_mayor"}, {"season": 2, "npc_id": "fishery_local_steward"}],
		"success", 3.0)


func _ch2_snapshot(mine_open: bool, repair: float, capacity: float, trust: float, fish: float, forest: float, mine_local_seat: bool = false, savings_nonneg: bool = true) -> Dictionary:
	return {
		"trust": trust, "reserve_fund": 5.0,
		"fishery_satisfaction": 30.0, "forest_satisfaction": 30.0, "mine_satisfaction": 30.0,
		"fish_stock": fish, "forest_health": forest,
		"mine_open": mine_open, "repair_progress": repair, "mine_capacity": capacity,
		"mine_local_seat": mine_local_seat, "all_savings_nonneg": savings_nonneg,
		"local_committee_seats": 1,
		"fishery_rep_affection": 0.0, "forest_rep_affection": 0.0, "mine_rep_affection": 0.0, "mayor_affection": 0.0,
		"investments_purchased": 0, "public_works_purchased": 0,
		"farm_savings": 10.0, "soil_fertility": 50.0,
	}


func _drive_ch2(h, label: String, snap: Dictionary, expected_outcome: String, expected_delta: float, expected_ceiling: float) -> Dictionary:
	var ch = ChapterModelScript.new()
	ch.start_chapter("mine_reopening", _ch2_snapshot(false, 0.0, 0.0, 30.0, 50.0, 50.0))
	h.assert_eq(label + " deadline 12", 12, ch.deadline_seasons)
	var final_result: Dictionary = {}
	for season in range(1, 13):
		final_result = ch.on_season_end(snap)
	h.assert_true(label + " chapter_finished", bool(final_result.get("chapter_finished", false)))
	h.assert_eq(label + " outcome", expected_outcome, String(final_result.get("outcome", "")))
	h.assert_close(label + " trust_delta", expected_delta, float(final_result.get("trust_delta", 0.0)))
	h.assert_close(label + " mine_ceiling", expected_ceiling, float(final_result.get("mine_ceiling", -1.0)))
	var ui: Dictionary = ch.get_ui_state()
	h.assert_eq(label + " ui status", expected_outcome, String(ui.get("status", "")))
	var sum: Dictionary = ui.get("outcome_summary", {})
	h.assert_false(label + " outcome_summary populated", sum.is_empty())
	h.assert_close(label + " summary mine_ceiling", expected_ceiling, float(sum.get("mine_ceiling", -1.0)))
	return final_result


func _run_ch2_success(h) -> void:
	var res := _drive_ch2(h, "ch2.success", _ch2_snapshot(true, 100.0, 95.0, 40.0, 60.0, 60.0), "success", 5.0, 0.0)
	h.assert_true("ch2.success flag mine_corporate_backing", bool(res.get("flags", {}).get("mine_corporate_backing", false)))


func _run_ch2_partial_shaky(h) -> void:
	# Mine reopened but trust floor missed -> partial, no cap.
	var res := _drive_ch2(h, "ch2.partial_shaky", _ch2_snapshot(true, 100.0, 80.0, 10.0, 60.0, 60.0), "partial", -2.0, 0.0)
	h.assert_true("ch2.partial_shaky flag mine_reopened_shaky", bool(res.get("flags", {}).get("mine_reopened_shaky", false)))


func _run_ch2_partial_scaled(h) -> void:
	# Not reopened but real legal progress -> company scales back: ceiling 70.
	var res := _drive_ch2(h, "ch2.partial_scaled", _ch2_snapshot(false, 75.0, 0.0, 40.0, 60.0, 60.0), "partial", -2.0, 70.0)
	h.assert_true("ch2.partial_scaled flag mine_scaled_back", bool(res.get("flags", {}).get("mine_scaled_back", false)))


func _run_ch2_failure(h) -> void:
	# Little legal progress -> Shoestring Mine: ceiling 40.
	var res := _drive_ch2(h, "ch2.failure", _ch2_snapshot(false, 30.0, 0.0, 40.0, 60.0, 60.0), "failure", -8.0, 40.0)
	h.assert_true("ch2.failure flag mine_shoestring", bool(res.get("flags", {}).get("mine_shoestring", false)))


func _run_ch2_repair_boundary(h) -> void:
	# Partial repair threshold is 60: exactly 60 earns the scaled-back partial, 59.9 fails.
	_drive_ch2(h, "ch2.repair_at_60", _ch2_snapshot(false, 60.0, 0.0, 40.0, 60.0, 60.0), "partial", -2.0, 70.0)
	_drive_ch2(h, "ch2.repair_below_60", _ch2_snapshot(false, 59.9, 0.0, 40.0, 60.0, 60.0), "failure", -8.0, 40.0)


func _run_ch2_carry_flags(h) -> void:
	# Prior-chapter outcome flags carried via start_chapter's carry_flags param drive the description.
	var ch = ChapterModelScript.new()
	ch.start_chapter("mine_reopening", _ch2_snapshot(false, 0.0, 0.0, 30.0, 50.0, 50.0), {"caretaker_restoration_failed": true})
	var ui: Dictionary = ch.get_ui_state()
	h.assert_true("ch2.carry failed-variant description", String(ui.get("description", "")).contains("prove last year wrong"))
	var ch2 = ChapterModelScript.new()
	ch2.start_chapter("mine_reopening", _ch2_snapshot(false, 0.0, 0.0, 30.0, 50.0, 50.0))
	var ui2: Dictionary = ch2.get_ui_state()
	h.assert_true("ch2.carry default description", String(ui2.get("description", "")).contains("held its charter review together"))
	# Ch0 -> Ch1 flag carry (latent bug fixed alongside Ch2): mayor_disappointed variant now renders.
	var ch1 = ChapterModelScript.new()
	ch1.start_chapter("emergency_caretaker", _make_snapshot(0.0, 0.0, 50.0, 50.0, 0), {"mayor_disappointed": true})
	var ui1: Dictionary = ch1.get_ui_state()
	h.assert_true("ch1.carry mayor_disappointed description", String(ui1.get("description", "")).contains("rough start"))


func _run_chained_ch1_ch2(h) -> void:
	# Ch1 success then Ch2 start (mirrors main.gd's _pending_chapter_start flow).
	var ch = ChapterModelScript.new()
	ch.start_chapter("emergency_caretaker", _make_snapshot(0.0, 0.0, 50.0, 50.0, 0))
	var ch1_final: Dictionary = {}
	for season in range(1, 11):
		ch1_final = ch.on_season_end(_make_snapshot(50.0, 40.0, 60.0, 60.0, 1))
	h.assert_eq("chain12 ch1 outcome success", "success", String(ch1_final.get("outcome", "")))
	ch.start_chapter("mine_reopening", _ch2_snapshot(false, 0.0, 0.0, 45.0, 60.0, 60.0), ch1_final.get("flags", {}))
	h.assert_true("chain12 ch2 active", ch.is_active())
	h.assert_eq("chain12 ch2 id", "mine_reopening", ch.current_chapter_id)
	h.assert_eq("chain12 ch2 elapsed reset", 0, ch.elapsed_seasons)
	h.assert_eq("chain12 ch2 deadline 12", 12, ch.deadline_seasons)
	var ch2_final: Dictionary = {}
	for season in range(1, 13):
		ch2_final = ch.on_season_end(_ch2_snapshot(true, 100.0, 90.0, 45.0, 60.0, 60.0))
	h.assert_eq("chain12 ch2 outcome success", "success", String(ch2_final.get("outcome", "")))


func _ch3_snapshot(hotel_active: bool, construction: float, trust: float, fish: float, forest: float, env: float, reserve: float = 5.0, savings_nonneg: bool = true) -> Dictionary:
	return {
		"trust": trust, "reserve_fund": reserve,
		"fishery_satisfaction": 30.0, "forest_satisfaction": 30.0, "mine_satisfaction": 30.0,
		"fish_stock": fish, "forest_health": forest,
		"mine_open": true, "repair_progress": 100.0, "mine_capacity": 80.0,
		"mine_local_seat": false, "all_savings_nonneg": savings_nonneg,
		"hotel_active": hotel_active, "hotel_construction": construction, "env_quality": env,
		"local_committee_seats": 1,
		"fishery_rep_affection": 0.0, "forest_rep_affection": 0.0, "mine_rep_affection": 0.0, "mayor_affection": 0.0,
		"investments_purchased": 0, "public_works_purchased": 0,
		"farm_savings": 10.0, "soil_fertility": 50.0,
	}


func _drive_ch3(h, label: String, snap: Dictionary, expected_outcome: String, expected_delta: float, expected_mult: float, expected_force_open: bool) -> Dictionary:
	var ch = ChapterModelScript.new()
	ch.start_chapter("hotel_resort", _ch3_snapshot(false, 0.0, 30.0, 50.0, 50.0, 0.05))
	h.assert_eq(label + " deadline 12", 12, ch.deadline_seasons)
	var final_result: Dictionary = {}
	for season in range(1, 13):
		final_result = ch.on_season_end(snap)
	h.assert_true(label + " chapter_finished", bool(final_result.get("chapter_finished", false)))
	h.assert_eq(label + " outcome", expected_outcome, String(final_result.get("outcome", "")))
	h.assert_close(label + " trust_delta", expected_delta, float(final_result.get("trust_delta", 0.0)))
	h.assert_close(label + " demand_multiplier", expected_mult, float(final_result.get("hotel_demand_multiplier", -1.0)))
	h.assert_eq(label + " force_open", expected_force_open, bool(final_result.get("hotel_force_open", false)))
	var ui: Dictionary = ch.get_ui_state()
	h.assert_eq(label + " ui status", expected_outcome, String(ui.get("status", "")))
	var sum: Dictionary = ui.get("outcome_summary", {})
	h.assert_false(label + " outcome_summary populated", sum.is_empty())
	h.assert_close(label + " summary demand_multiplier", expected_mult, float(sum.get("demand_multiplier", -1.0)))
	h.assert_eq(label + " summary stability_total 4", 4, int(sum.get("stability_total", 0)))
	return final_result


func _run_ch3_success(h) -> void:
	# Resort open + trust>=60 + fish/forest>=250 -> luxury eco-resort: +5, demand x1.25.
	var res := _drive_ch3(h, "ch3.success", _ch3_snapshot(true, 100.0, 70.0, 300.0, 300.0, 0.45), "success", 5.0, 1.25, false)
	h.assert_true("ch3.success flag hotel_eco_resort", bool(res.get("flags", {}).get("hotel_eco_resort", false)))


func _run_ch3_partial_shaky(h) -> void:
	# Resort open but trust floor missed -> partial (shaky), demand x1.0, no force-open.
	var res := _drive_ch3(h, "ch3.partial_shaky", _ch3_snapshot(true, 100.0, 50.0, 300.0, 300.0, 0.30), "partial", -2.0, 1.0, false)
	h.assert_true("ch3.partial_shaky flag hotel_resort_shaky", bool(res.get("flags", {}).get("hotel_resort_shaky", false)))


func _run_ch3_partial_scaled(h) -> void:
	# Not open but real construction progress -> scaled-back resort: force-open at x0.7.
	var res := _drive_ch3(h, "ch3.partial_scaled", _ch3_snapshot(false, 75.0, 70.0, 300.0, 300.0, 0.30), "partial", -2.0, 0.7, true)
	h.assert_true("ch3.partial_scaled flag hotel_scaled_back", bool(res.get("flags", {}).get("hotel_scaled_back", false)))


func _run_ch3_failure(h) -> void:
	# Little construction progress -> Budget Motel: force-open at x0.4.
	var res := _drive_ch3(h, "ch3.failure", _ch3_snapshot(false, 30.0, 70.0, 300.0, 300.0, 0.30), "failure", -8.0, 0.4, true)
	h.assert_true("ch3.failure flag hotel_budget_motel", bool(res.get("flags", {}).get("hotel_budget_motel", false)))


func _run_ch3_construction_boundary(h) -> void:
	# Partial construction threshold is 60: exactly 60 earns scaled-back partial, 59.9 fails to motel.
	_drive_ch3(h, "ch3.construction_at_60", _ch3_snapshot(false, 60.0, 70.0, 300.0, 300.0, 0.30), "partial", -2.0, 0.7, true)
	_drive_ch3(h, "ch3.construction_below_60", _ch3_snapshot(false, 59.9, 70.0, 300.0, 300.0, 0.30), "failure", -8.0, 0.4, true)


func _run_ch3_env_boundary(h) -> void:
	# Environmental quality is now a primary floor: exactly 0.45 passes, just below is partial.
	_drive_ch3(h, "ch3.env_at_045", _ch3_snapshot(true, 100.0, 70.0, 300.0, 300.0, 0.45), "success", 5.0, 1.25, false)
	_drive_ch3(h, "ch3.env_below_045", _ch3_snapshot(true, 100.0, 70.0, 300.0, 300.0, 0.4499), "partial", -2.0, 1.0, false)


func _run_ch3_carry_flags(h) -> void:
	# Prior-chapter mine outcome flags drive the Ch3 description variant.
	var ch = ChapterModelScript.new()
	ch.start_chapter("hotel_resort", _ch3_snapshot(false, 0.0, 30.0, 50.0, 50.0, 0.05), {"mine_shoestring": true})
	var ui: Dictionary = ch.get_ui_state()
	h.assert_true("ch3.carry shoestring-variant description", String(ui.get("description", "")).contains("lifeline"))
	var ch2 = ChapterModelScript.new()
	ch2.start_chapter("hotel_resort", _ch3_snapshot(false, 0.0, 30.0, 50.0, 50.0, 0.05), {"mine_corporate_backing": true})
	var ui2: Dictionary = ch2.get_ui_state()
	h.assert_true("ch3.carry backing-variant description", String(ui2.get("description", "")).contains("second anchor industry"))


func _run_chained_ch2_ch3(h) -> void:
	# Ch2 success then Ch3 start (mirrors main.gd's _pending_chapter_start flow).
	var ch = ChapterModelScript.new()
	ch.start_chapter("mine_reopening", _ch2_snapshot(false, 0.0, 0.0, 45.0, 60.0, 60.0))
	var ch2_final: Dictionary = {}
	for season in range(1, 13):
		ch2_final = ch.on_season_end(_ch2_snapshot(true, 100.0, 90.0, 45.0, 60.0, 60.0))
	h.assert_eq("chain23 ch2 outcome success", "success", String(ch2_final.get("outcome", "")))
	ch.start_chapter("hotel_resort", _ch3_snapshot(false, 0.0, 45.0, 60.0, 60.0, 0.06), ch2_final.get("flags", {}))
	h.assert_true("chain23 ch3 active", ch.is_active())
	h.assert_eq("chain23 ch3 id", "hotel_resort", ch.current_chapter_id)
	h.assert_eq("chain23 ch3 elapsed reset", 0, ch.elapsed_seasons)
	h.assert_eq("chain23 ch3 deadline 12", 12, ch.deadline_seasons)
	# Backing flag carried from Ch2 success drives the optimistic Ch3 description.
	h.assert_true("chain23 ch3 backing description", String(ch.get_ui_state().get("description", "")).contains("second anchor industry"))
	var ch3_final: Dictionary = {}
	for season in range(1, 13):
		ch3_final = ch.on_season_end(_ch3_snapshot(true, 100.0, 70.0, 300.0, 300.0, 0.45))
	h.assert_eq("chain23 ch3 outcome success", "success", String(ch3_final.get("outcome", "")))


func _ch4_snapshot(trust: float, fish: float, forest: float, savings_nonneg: bool, reserve: float, sat: float = 30.0, soil: float = 50.0) -> Dictionary:
	return {
		"trust": trust, "reserve_fund": reserve,
		"fishery_satisfaction": sat, "forest_satisfaction": sat, "mine_satisfaction": sat,
		"fish_stock": fish, "forest_health": forest,
		"mine_open": true, "repair_progress": 100.0, "mine_capacity": 80.0,
		"mine_local_seat": false, "all_savings_nonneg": savings_nonneg,
		"hotel_active": true, "hotel_construction": 100.0, "env_quality": 0.30,
		"local_committee_seats": 1,
		"fishery_rep_affection": 0.0, "forest_rep_affection": 0.0, "mine_rep_affection": 0.0, "mayor_affection": 0.0,
		"investments_purchased": 0, "public_works_purchased": 0,
		"farm_savings": 10.0, "soil_fertility": soil,
	}


func _drive_ch4(h, label: String, snap: Dictionary, expected_outcome: String, expected_delta: float, expected_mult: float, expected_wipe: bool) -> Dictionary:
	var ch = ChapterModelScript.new()
	ch.start_chapter("town_charter", _ch4_snapshot(30.0, 50.0, 50.0, false, 5.0))
	h.assert_eq(label + " deadline 16", 16, ch.deadline_seasons)
	var final_result: Dictionary = {}
	for season in range(1, 17):
		final_result = ch.on_season_end(snap)
	h.assert_true(label + " chapter_finished", bool(final_result.get("chapter_finished", false)))
	h.assert_eq(label + " outcome", expected_outcome, String(final_result.get("outcome", "")))
	h.assert_close(label + " trust_delta", expected_delta, float(final_result.get("trust_delta", 0.0)))
	h.assert_close(label + " charter_income_multiplier", expected_mult, float(final_result.get("charter_income_multiplier", -1.0)))
	h.assert_eq(label + " reserve_wipe", expected_wipe, bool(final_result.get("charter_reserve_wipe", false)))
	var ui: Dictionary = ch.get_ui_state()
	h.assert_eq(label + " ui status", expected_outcome, String(ui.get("status", "")))
	var sum: Dictionary = ui.get("outcome_summary", {})
	h.assert_false(label + " outcome_summary populated", sum.is_empty())
	h.assert_close(label + " summary charter_income_multiplier", expected_mult, float(sum.get("charter_income_multiplier", -1.0)))
	h.assert_eq(label + " summary stability_total 6", 6, int(sum.get("stability_total", 0)))
	return final_result


func _run_ch4_success(h) -> void:
	# All 5 primary pass (trust>=40, no collapse, debts cleared, town solvent) -> charter saved: +5, x1.10.
	var res := _drive_ch4(h, "ch4.success", _ch4_snapshot(50.0, 60.0, 60.0, true, 40.0), "success", 5.0, 1.10, false)
	h.assert_true("ch4.success flag charter_saved", bool(res.get("flags", {}).get("charter_saved", false)))


func _run_ch4_partial(h) -> void:
	# Trust below the hold-line (40) but above the partial floor (25), other 4 pillars hold -> probation: -2, x1.0.
	var res := _drive_ch4(h, "ch4.partial", _ch4_snapshot(30.0, 60.0, 60.0, true, 40.0), "partial", -2.0, 1.0, false)
	h.assert_true("ch4.partial flag charter_probation", bool(res.get("flags", {}).get("charter_probation", false)))


func _run_ch4_failure(h) -> void:
	# Trust below the partial floor (25) -> charter revoked: -8, x0.75, reserve wiped.
	var res := _drive_ch4(h, "ch4.failure", _ch4_snapshot(10.0, 60.0, 60.0, true, 40.0), "failure", -8.0, 0.75, true)
	h.assert_true("ch4.failure flag charter_revoked", bool(res.get("flags", {}).get("charter_revoked", false)))


func _run_ch4_stability_boundary(h) -> void:
	# Partial requires >=5 of 6 pillars. Exactly 5 (reserve insolvent) with trust held -> partial;
	# dropping a second pillar (debts owed too) -> only 4 pass -> failure.
	_drive_ch4(h, "ch4.stability_5", _ch4_snapshot(50.0, 60.0, 60.0, true, -5.0), "partial", -2.0, 1.0, false)
	_drive_ch4(h, "ch4.stability_4", _ch4_snapshot(50.0, 60.0, 60.0, false, -5.0), "failure", -8.0, 0.75, true)


func _run_ch4_sat_floor(h) -> void:
	# The committee-satisfaction floor is a primary check on the AVERAGE of the 3 sats, at 30.
	# Exactly 30 passes (success when all else is green); just below drops to partial (probation),
	# NOT revocation -- neglecting committees costs the top tier but doesn't lose the charter.
	_drive_ch4(h, "ch4.sat_at_30", _ch4_snapshot(50.0, 60.0, 60.0, true, 40.0, 30.0), "success", 5.0, 1.10, false)
	var res := _drive_ch4(h, "ch4.sat_below_30", _ch4_snapshot(50.0, 60.0, 60.0, true, 40.0, 29.0), "partial", -2.0, 1.0, false)
	h.assert_true("ch4.sat_below_30 flag charter_probation", bool(res.get("flags", {}).get("charter_probation", false)))


func _run_ch4_carry_flags(h) -> void:
	# Prior fail-forward flags drive the austerity description; a full-industry run drives the "formality" variant.
	var ch = ChapterModelScript.new()
	ch.start_chapter("town_charter", _ch4_snapshot(30.0, 50.0, 50.0, false, 5.0), {"mine_shoestring": true, "hotel_budget_motel": true})
	h.assert_true("ch4.carry austerity-variant description", String(ch.get_ui_state().get("description", "")).contains("austerity"))
	var ch2 = ChapterModelScript.new()
	ch2.start_chapter("town_charter", _ch4_snapshot(30.0, 50.0, 50.0, false, 5.0), {"mine_corporate_backing": true, "hotel_eco_resort": true})
	h.assert_true("ch4.carry formality-variant description", String(ch2.get_ui_state().get("description", "")).contains("formality"))


func _run_chained_ch3_ch4(h) -> void:
	# Ch3 success then Ch4 start (mirrors main.gd's terminal _pending_chapter_start flow).
	var ch = ChapterModelScript.new()
	ch.start_chapter("hotel_resort", _ch3_snapshot(false, 0.0, 45.0, 60.0, 60.0, 0.06))
	var ch3_final: Dictionary = {}
	for season in range(1, 13):
		ch3_final = ch.on_season_end(_ch3_snapshot(true, 100.0, 70.0, 300.0, 300.0, 0.45))
	h.assert_eq("chain34 ch3 outcome success", "success", String(ch3_final.get("outcome", "")))
	ch.start_chapter("town_charter", _ch4_snapshot(30.0, 50.0, 50.0, false, 5.0), ch3_final.get("flags", {}))
	h.assert_true("chain34 ch4 active", ch.is_active())
	h.assert_eq("chain34 ch4 id", "town_charter", ch.current_chapter_id)
	h.assert_eq("chain34 ch4 elapsed reset", 0, ch.elapsed_seasons)
	h.assert_eq("chain34 ch4 deadline 16", 16, ch.deadline_seasons)
	var ch4_final: Dictionary = {}
	for season in range(1, 17):
		ch4_final = ch.on_season_end(_ch4_snapshot(50.0, 60.0, 60.0, true, 40.0))
	h.assert_eq("chain34 ch4 outcome success", "success", String(ch4_final.get("outcome", "")))
	h.assert_eq("chain34 ch4 chapter_id echo", "town_charter", String(ch4_final.get("chapter_id", "")))


func _assert_telemetry(h) -> void:
	h.assert_true("telemetry file exists", FileAccess.file_exists(TELEMETRY_PATH))
	var f := FileAccess.open(TELEMETRY_PATH, FileAccess.READ)
	if f == null:
		h.assert_true("telemetry file open", false)
		return
	var lines: Array = []
	while not f.eof_reached():
		var line: String = f.get_line()
		if line.strip_edges() != "":
			lines.append(line)
	f.close()
	# Ch1 scenarios: 3 × 10 = 30; Ch0 scenarios: 4 × 4 = 16; chained: 4 + 10 = 14. Total = 60.
	h.assert_eq("telemetry line count = 60", 60, lines.size())
	var json := JSON.new()
	h.assert_eq("line 1 parses", OK, json.parse(lines[0]))
	h.assert_eq("line 1 outcome=active", "active", String(json.data.get("outcome", "")))
	h.assert_eq("line 31 parses", OK, json.parse(lines[30]))
	h.assert_eq("line 31 chapter=farm_solvency", "farm_solvency", String(json.data.get("chapter", "")))
	h.assert_eq("line 34 parses", OK, json.parse(lines[33]))
	h.assert_eq("line 34 outcome=success", "success", String(json.data.get("outcome", "")))
	h.assert_true("line 34 mayor_visited", bool(json.data.get("mayor_visited", false)))
