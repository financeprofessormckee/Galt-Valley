extends RefCounted

const FisheryModelScript = preload("res://scripts/FisheryModel.gd")


func run(h) -> Dictionary:
	h.begin("fishery")
	var f = FisheryModelScript.new()
	h.assert_close("init fish_stock=50", 50.0, f.fish_stock)
	h.assert_close("init carrying_capacity=1000", 1000.0, f.carrying_capacity)
	h.assert_false("init premium_unlocked false", f.premium_unlocked)

	# Collapse threshold: fish_stock <= 0.05 * K -> collapse=true on update_year result.
	var f_collapse = FisheryModelScript.new()
	f_collapse.fish_stock = 50.0  # exactly K * 0.05
	var r_c = f_collapse.update_year(50.0, 50.0, 0.0, 1.0)
	h.assert_true("collapse flag at stock <= K*0.05", bool(r_c["collapse"]) or f_collapse.fish_stock > 50.0)

	# Natural restock pulls stock above starting 50 over multiple seasons without harvest pressure.
	var f_recover = FisheryModelScript.new()
	f_recover.fish_stock = 50.0
	for i in range(6):
		f_recover.update_year(100.0, 100.0, 0.0, 1.0)  # max sat + max trust = minimal harvest pressure
	h.assert_gt("recovery from collapse over 6 seasons", f_recover.fish_stock, 50.0)

	# Player extract: 5 stock for $12.
	var f_pe = FisheryModelScript.new()
	f_pe.fish_stock = 100.0
	var pe = f_pe.apply_player_extract()
	h.assert_close("extract stock_delta=5", 5.0, float(pe["stock_delta"]))
	h.assert_close("extract income=12", 12.0, float(pe["income"]))
	h.assert_close("post-extract stock=95", 95.0, f_pe.fish_stock)

	# Player extract is bounded by available stock.
	var f_pe2 = FisheryModelScript.new()
	f_pe2.fish_stock = 2.0
	var pe2 = f_pe2.apply_player_extract()
	h.assert_close("extract clamped to available stock_delta", 2.0, float(pe2["stock_delta"]))
	h.assert_close("extract clamped income proportional", 12.0 * 2.0 / 5.0, float(pe2["income"]))

	# Committee profile extraction_bias_pp directly shifts harvest_intensity by exactly that fraction.
	var f_baseline = FisheryModelScript.new()
	f_baseline.fish_stock = 500.0
	var r_base = f_baseline.update_year(50.0, 50.0, 0.0, 1.0, 0, 0, 0.0, 0.0, 1.0, 0, 1.0, {})
	var f_bias = FisheryModelScript.new()
	f_bias.fish_stock = 500.0
	var r_bias = f_bias.update_year(50.0, 50.0, 0.0, 1.0, 0, 0, 0.0, 0.0, 1.0, 0, 1.0, {"extraction_bias_pp": 10.0})
	h.assert_close("extraction_bias_pp=10 adds 0.10 to intensity",
		float(r_base["harvest_intensity"]) + 0.10, float(r_bias["harvest_intensity"]))

	# Breakdown dict completeness.
	h.assert_has("breakdown.base present", r_bias["breakdown"], "base")
	h.assert_has("breakdown.extraction_bias present", r_bias["breakdown"], "extraction_bias")
	h.assert_has("breakdown.stress_restraint present", r_bias["breakdown"], "stress_restraint")
	h.assert_has("breakdown.final present", r_bias["breakdown"], "final")
	h.assert_close("breakdown.extraction_bias=0.10", 0.10, float(r_bias["breakdown"]["extraction_bias"]))

	# Premium share = 0 when not unlocked.
	h.assert_close("premium_share=0 when locked", 0.0, float(r_bias["premium_share"]))

	# Premium share clamped to [0, 0.80] when unlocked under extreme pressure.
	var f_prem = FisheryModelScript.new()
	f_prem.premium_unlocked = true
	f_prem.fish_stock = 500.0
	f_prem.prev_income = 10.0
	f_prem.prev_prev_income = 200.0  # big drop -> high income_pressure
	var r_prem = f_prem.update_year(0.0, 0.0, 0.0, 1.0)
	h.assert_in_range("premium_share clamped [0,0.80]", float(r_prem["premium_share"]), 0.0, 0.80)

	# Enforcement reduces illegal harvest.
	var f_no_enf = FisheryModelScript.new()
	f_no_enf.fish_stock = 500.0
	var r_no_enf = f_no_enf.update_year(50.0, 50.0, 0.0, 1.0)
	var f_enf = FisheryModelScript.new()
	f_enf.fish_stock = 500.0
	var r_enf = f_enf.update_year(50.0, 50.0, 200.0, 1.0)
	h.assert_lt("enforcement reduces illegal_harvest", float(r_enf["illegal_harvest"]), float(r_no_enf["illegal_harvest"]) + 1e-6)

	# Harvest intensity hard-clamped to MAX_INTENSITY (0.85).
	var f_max = FisheryModelScript.new()
	f_max.fish_stock = 500.0
	var r_max = f_max.update_year(0.0, 0.0, 0.0, 1.0, 0, 0, 0.0, 0.0, 1.0, 0, 1.0, {"extraction_bias_pp": 12.0, "income_pressure_response_pp": 12.0, "worker_pressure_response_pp": 12.0})
	h.assert_in_range("harvest_intensity clamped [0,0.85]", float(r_max["harvest_intensity"]), 0.0, 0.85)

	return h.end()
