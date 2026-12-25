extends SceneTree

# Balance analysis runner (NOT a pass/fail gate — kept out of run_all.gd).
# Plays each archetype strategy through Chapter 0 -> Chapter 1 and prints the
# season-by-season trajectory + a verdict table.
#
# Run: godot --headless --script res://tests/balance/run_balance.gd

const BalanceSim = preload("res://tests/balance/balance_sim.gd")
const Strategies = preload("res://tests/balance/strategies.gd")

const SEEDS: Array = [1, 7, 42, 3, 11, 19, 23, 31, 47, 59]
const TOTAL_SEASONS: int = 54  # Ch0 (4) + Ch1 (10) + Ch2 (12) + Ch3 (12) + Ch4 (16)


func _initialize() -> void:
	print("=== Galt Valley balance pass: Ch0 -> Ch4 (full arc) ===")
	if not _fidelity_check():
		push_error("FIDELITY CHECK FAILED — balance_sim has drifted from the main.gd loop; tune results are untrustworthy.")
		quit(1)
		return
	var strategies = Strategies.new()
	var verdict: Array = []
	for strat in strategies.all():
		print("\n################ STRATEGY: %s ################" % strat["name"])
		var ch0_outcomes: Array = []
		var ch1_outcomes: Array = []
		var ch2_outcomes: Array = []
		var ch3_outcomes: Array = []
		var ch4_outcomes: Array = []
		for seed in SEEDS:
			var res: Dictionary = _run_one(strat, seed)
			ch0_outcomes.append(res["ch0"])
			ch1_outcomes.append(res["ch1"])
			ch2_outcomes.append(res["ch2"])
			ch3_outcomes.append(res["ch3"])
			ch4_outcomes.append(res["ch4"])
			if seed == SEEDS[0]:
				_print_trajectory(res["trajectory"])
		verdict.append({
			"name": strat["name"],
			"ch0": ch0_outcomes,
			"ch1": ch1_outcomes,
			"ch2": ch2_outcomes,
			"ch3": ch3_outcomes,
			"ch4": ch4_outcomes,
		})
	_print_verdict(verdict)
	quit(0)


# Guards the ported loop against drift. Can't compare to a live main.gd (it needs the UI
# scene), so we cross-check (a) the burned-wreck boot state the integration suite asserts
# about main.gd's graph, and (b) a deterministic first naive season captured from this port.
# If main.gd's loop changes materially, these baselines should be re-derived deliberately.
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
	# One deterministic naive season (seed 1) — baseline captured from this port.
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


func _run_one(strat: Dictionary, seed: int) -> Dictionary:
	var sim = BalanceSim.new(seed)
	sim.start_chapter("farm_solvency")
	var actions_fn: Callable = strat["actions"]
	var ch0_outcome: String = "(none)"
	var ch1_outcome: String = "(none)"
	var ch2_outcome: String = "(none)"
	var ch3_outcome: String = "(none)"
	var ch4_outcome: String = "(none)"
	for i in range(TOTAL_SEASONS):
		var acts: Array = actions_fn.call(sim)
		var result: Dictionary = sim.run_season(strat, acts)
		if bool(result.get("chapter_finished", false)):
			var fid: String = String(result.get("chapter_id", ""))
			if fid == "farm_solvency":
				ch0_outcome = String(result.get("outcome", "?"))
			elif fid == "emergency_caretaker":
				ch1_outcome = String(result.get("outcome", "?"))
			elif fid == "mine_reopening":
				ch2_outcome = String(result.get("outcome", "?"))
			elif fid == "hotel_resort":
				ch3_outcome = String(result.get("outcome", "?"))
			elif fid == "town_charter":
				ch4_outcome = String(result.get("outcome", "?"))
	return {"ch0": ch0_outcome, "ch1": ch1_outcome, "ch2": ch2_outcome, "ch3": ch3_outcome, "ch4": ch4_outcome, "trajectory": sim.trajectory}


func _print_trajectory(traj: Array) -> void:
	print("  seed=%d trajectory (Y/S | chapter | trust | farmSav | soil | fish | forest | sats f/o/m | seats | res | mine/hotel | event)" % SEEDS[0])
	for e in traj:
		var mh: String = "%s/%s" % [("M" if bool(e.get("mine_open", false)) else "-"), ("H" if bool(e.get("hotel_active", false)) else "-")]
		var line: String = "  %d/%d | %-18s | tr %5.1f | farm %7.2f | soil %4.1f | fish %6.1f | for %6.1f | sat %4.1f/%4.1f/%4.1f | seats %d | res %6.1f | %s | %s%s" % [
			int(e["year"]), int(e["season"]),
			String(e["chapter_id_at_eval"]),
			float(e["trust"]),
			float(e["farm_savings"]),
			float(e["soil_fertility"]),
			float(e["fish_stock"]),
			float(e["forest_health"]),
			float(e["fishery_satisfaction"]), float(e["forest_satisfaction"]), float(e["mine_satisfaction"]),
			int(e["local_committee_seats"]),
			float(e.get("reserve_fund", 0.0)),
			mh,
			("FIRE " if bool(e["fire_event"]) else ""),
			(("[%s -> %s]" % [String(e["chapter_id_at_eval"]), String(e["outcome"])]) if bool(e["chapter_finished"]) else String(e.get("event_name", ""))),
		]
		print(line)


func _print_verdict(verdict: Array) -> void:
	print("\n=== VERDICT TABLE (outcomes across seeds %s) ===" % str(SEEDS))
	print("%-18s | %-22s | %-22s | %-22s | %-22s | %-22s" % ["strategy", "Ch0 (tutorial)", "Ch1 (charter)", "Ch2 (mine)", "Ch3 (resort)", "Ch4 (town charter)"])
	print(String("-").repeat(140))
	for v in verdict:
		print("%-18s | %-22s | %-22s | %-22s | %-22s | %-22s" % [String(v["name"]), str(v["ch0"]), str(v["ch1"]), str(v["ch2"]), str(v["ch3"]), str(v["ch4"])])
	print("\nInterpretation: a chapter is well-tuned if a competent strategy wins it with margin")
	print("and the naive strategy fails it. Coin-flips across seeds = too swingy; all-success or")
	print("all-failure regardless of strategy = trivial or broken. Ch4 is the fail-forward test:")
	print("a fail-forwarded run (shoestring mine + budget motel) SHOULD find Ch4 brutal but survivable.")
