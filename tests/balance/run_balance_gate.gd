extends SceneTree

# Balance regression GATE (pass/fail, unlike run_balance.gd's analysis-only printout).
# Replays every archetype x seed and diffs the outcome matrix against golden_outcomes.json.
# Deliberately kept OUT of tests/run_all.gd — this is a separate, heavier check to run after
# any change to scripts/ or main.gd's season loop (see prototype CLAUDE.md checklist).
#
# Run (check):        godot --headless --script res://tests/balance/run_balance_gate.gd
# Run (regenerate):   godot --headless --script res://tests/balance/run_balance_gate.gd -- --write-golden

const BalanceSim = preload("res://tests/balance/balance_sim.gd")
const Strategies = preload("res://tests/balance/strategies.gd")

const SEEDS: Array = [1, 7, 42, 3, 11, 19, 23, 31, 47, 59]
const TOTAL_SEASONS: int = 54  # Ch0 (4) + Ch1 (10) + Ch2 (12) + Ch3 (12) + Ch4 (16)
const GOLDEN_PATH: String = "res://tests/balance/golden_outcomes.json"
const CHAPTERS: Array = ["ch0", "ch1", "ch2", "ch3", "ch4"]
const BORDERLINE_TARGET_CHAPTER: String = "ch3"
const FLIP_MIN: int = 2
const FLIP_MAX: int = 4
const OUTCOME_RANK: Dictionary = {"failure": 0, "partial": 1, "success": 2}


func _initialize() -> void:
	print("=== Galt Valley balance regression gate ===")
	if not _fidelity_check():
		push_error("FIDELITY CHECK FAILED — balance_sim has drifted from the main.gd loop; gate results are untrustworthy.")
		quit(1)
		return
	var write_golden: bool = "--write-golden" in OS.get_cmdline_user_args()
	var neutral_matrix: Dictionary = _run_matrix(false)
	var matrix: Dictionary = _run_matrix(true)
	var golden: Dictionary = _load_golden()
	if write_golden:
		_write_golden(matrix)
		print("Golden file written: %s" % ProjectSettings.globalize_path(GOLDEN_PATH))
		quit(0)
		return
	var violations: Array = _allowed_outcome_violations(golden, matrix)
	var flips: Dictionary = _print_flip_report(neutral_matrix, matrix)
	var borderline_flips: int = _borderline_flip_count(flips)
	if violations.is_empty() and borderline_flips >= FLIP_MIN and borderline_flips <= FLIP_MAX:
		print("GATE: PASS (%d strategies x %d seeds x %d chapters; allowed outcomes valid)" % [matrix.size(), SEEDS.size(), CHAPTERS.size()])
		quit(0)
	else:
		print("GATE: FAIL (%d allowed-outcome violations)" % violations.size())
		for v in violations:
			print("  POLICY FAIL: %s" % v)
		if borderline_flips < FLIP_MIN or borderline_flips > FLIP_MAX:
			print("  POLICY FAIL: Borderline %s flips=%d, expected [%d, %d]" % [BORDERLINE_TARGET_CHAPTER, borderline_flips, FLIP_MIN, FLIP_MAX])
		quit(1)


# Guards the ported loop against drift — same checks as run_balance.gd's preflight, duplicated
# here so this gate has no dependency on that analysis-only script.
func _fidelity_check() -> bool:
	var ok: bool = true
	var sim = BalanceSim.new(1)
	sim.start_chapter("farm_solvency")
	ok = _expect(ok, "boot trust=0", sim.trust.trust, 0.0, 0.0001)
	ok = _expect(ok, "boot fish=50", sim.fishery.fish_stock, 50.0, 0.0001)
	ok = _expect(ok, "boot tree=50", sim.forest.tree_stock, 50.0, 0.0001)
	ok = _expect(ok, "boot soil=10", sim.farm.soil_fertility, 10.0, 0.0001)
	ok = _expect(ok, "boot farm_savings=-40 (Ch0)", sim.savings.farm_savings, -40.0, 0.0001)
	if sim.composition.count_local_committee_seats(sim.npc) != 0:
		print("  FIDELITY FAIL: boot expected 0 local seats"); ok = false
	var strat: Dictionary = Strategies.new().naive()
	sim.run_season(strat, [])
	var e: Dictionary = sim.trajectory[0]
	ok = _expect(ok, "naive S1 trust", float(e["trust"]), 0.0, 0.1)
	ok = _expect(ok, "naive S1 farm_savings", float(e["farm_savings"]), -43.125, 0.5)
	ok = _expect(ok, "naive S1 fish_stock", float(e["fish_stock"]), 29.61, 0.5)
	ok = _expect(ok, "naive S1 forest_health", float(e["forest_health"]), 13.23, 0.5)
	print("FIDELITY: %s" % ("PASS" if ok else "FAIL"))
	return ok


func _expect(ok: bool, label: String, got: float, want: float, tol: float) -> bool:
	if absf(got - want) > tol:
		print("  FIDELITY FAIL: %s got %.4f want %.4f" % [label, got, want])
		return false
	return ok


func _run_matrix(events_enabled: bool) -> Dictionary:
	var strategies = Strategies.new()
	var matrix: Dictionary = {}
	for strat in strategies.all():
		var per_seed: Dictionary = {}
		for seed in SEEDS:
			per_seed[str(seed)] = _run_one(strat, seed, events_enabled)
		matrix[String(strat["name"])] = per_seed
	return matrix


func _run_one(strat: Dictionary, seed: int, events_enabled: bool = true) -> Dictionary:
	var sim = BalanceSim.new(seed)
	sim.set_events_enabled(events_enabled)
	sim.start_chapter("farm_solvency")
	var actions_fn: Callable = strat["actions"]
	var outcomes: Dictionary = {"ch0": "(none)", "ch1": "(none)", "ch2": "(none)", "ch3": "(none)", "ch4": "(none)"}
	const CHAPTER_ID_TO_KEY: Dictionary = {
		"farm_solvency": "ch0", "emergency_caretaker": "ch1", "mine_reopening": "ch2",
		"hotel_resort": "ch3", "town_charter": "ch4",
	}
	for i in range(TOTAL_SEASONS):
		var acts: Array = actions_fn.call(sim)
		var result: Dictionary = sim.run_season(strat, acts)
		if bool(result.get("chapter_finished", false)):
			var key: String = CHAPTER_ID_TO_KEY.get(String(result.get("chapter_id", "")), "")
			if key != "":
				outcomes[key] = String(result.get("outcome", "?"))
	return outcomes


func _outcome_rank(outcome: String) -> int:
	return int(OUTCOME_RANK.get(outcome, -1))


func _allowed_outcomes(strategy_name: String, baseline: String) -> Array:
	var base_rank: int = _outcome_rank(baseline)
	if base_rank < 0:
		return []
	var outcomes: Array = []
	for outcome in ["failure", "partial", "success"]:
		var rank: int = _outcome_rank(outcome)
		if strategy_name == "Restorer" or strategy_name == "Resort-builder":
			if rank >= base_rank:
				outcomes.append(outcome)
		elif strategy_name == "Naive/passive" or strategy_name == "Extractive":
			if rank <= base_rank:
				outcomes.append(outcome)
		elif abs(rank - base_rank) <= 1:
			outcomes.append(outcome)
	return outcomes


func _allowed_outcome_violations(reference: Dictionary, matrix: Dictionary) -> Array:
	var violations: Array = []
	if reference.is_empty():
		return ["golden file missing or invalid"]
	for strat_name in matrix.keys():
		for seed_key in matrix[strat_name].keys():
			for chapter_key in CHAPTERS:
				var base: String = String(reference.get(strat_name, {}).get(seed_key, {}).get(chapter_key, "MISSING"))
				var got: String = String(matrix[strat_name][seed_key][chapter_key])
				var allowed: Array = _allowed_outcomes(strat_name, base)
				if not (got in allowed):
					violations.append("%s seed=%s %s baseline=%s got=%s" % [strat_name, seed_key, chapter_key, base, got])
	return violations


func _print_flip_report(baseline: Dictionary, matrix: Dictionary) -> Dictionary:
	var flips: Dictionary = {}
	print("=== EVENT FLIP REPORT (event-enabled vs neutral baseline) ===")
	for strat_name in matrix.keys():
		var per_chapter: Dictionary = {}
		for chapter_key in CHAPTERS:
			var count: int = 0
			for seed_key in matrix[strat_name].keys():
				if String(baseline[strat_name][seed_key][chapter_key]) != String(matrix[strat_name][seed_key][chapter_key]):
					count += 1
			per_chapter[chapter_key] = count
		flips[strat_name] = per_chapter
		print("  %-22s | %s" % [strat_name, str(per_chapter)])
	return flips


func _borderline_flip_count(flips: Dictionary) -> int:
	return int(flips.get("Borderline", {}).get(BORDERLINE_TARGET_CHAPTER, 0))


func _load_golden() -> Dictionary:
	if not FileAccess.file_exists(GOLDEN_PATH):
		push_error("No golden file at %s — run with -- --write-golden first." % GOLDEN_PATH)
		return {}
	var f := FileAccess.open(GOLDEN_PATH, FileAccess.READ)
	var golden: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()
	return golden if typeof(golden) == TYPE_DICTIONARY else {}


func _write_golden(matrix: Dictionary) -> void:
	var f := FileAccess.open(GOLDEN_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(matrix, "\t"))
	f.close()
