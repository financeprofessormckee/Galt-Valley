extends RefCounted

const ForestModelScript = preload("res://scripts/ForestModel.gd")


func run(h) -> Dictionary:
	h.begin("forest")
	var f = ForestModelScript.new()
	h.assert_close("init tree_stock=50", 50.0, f.tree_stock)
	h.assert_close("init carrying_capacity=1000", 1000.0, f.carrying_capacity)

	# update_year caches last_logging_intensity for roll_fire to use.
	var f_cache = ForestModelScript.new()
	f_cache.tree_stock = 500.0
	var r_cache = f_cache.update_year(50.0, 50.0, 1.0)
	h.assert_close("last_logging_intensity cached", float(r_cache["logging_intensity"]), f_cache.last_logging_intensity)

	# Fire fires when maintenance=0 (effective_maintenance = 0, maintenance_effectiveness = 0).
	# fire_event = 0 < threshold = max(0.15, 0.30 - 0.05*fire_level + extra) -> true.
	var f_fire = ForestModelScript.new()
	f_fire.tree_stock = 500.0
	f_fire.update_year(50.0, 50.0, 1.0)
	var roll = f_fire.roll_fire(0.0, 1.0, 0, 0.0)
	h.assert_true("fire triggers with zero maintenance", bool(roll["fire_event"]))

	# High maintenance prevents fire.
	var f_safe = ForestModelScript.new()
	f_safe.tree_stock = 500.0
	f_safe.update_year(50.0, 50.0, 1.0)
	var roll_safe = f_safe.roll_fire(10000.0, 1.0, 0, 0.0)
	h.assert_false("fire prevented with abundant maintenance", bool(roll_safe["fire_event"]))

	# Fire damage reduces tree_stock by fire_damage_fraction (0.5).
	var f_dmg = ForestModelScript.new()
	f_dmg.tree_stock = 500.0
	f_dmg.update_year(50.0, 50.0, 1.0)
	var stock_before: float = f_dmg.tree_stock
	var roll_dmg = f_dmg.roll_fire(0.0, 1.0, 0, 0.0)
	h.assert_close("fire halves tree_stock", stock_before * 0.5, float(roll_dmg["tree_stock"]))

	# fire_level reduces fire threshold (fewer fires when invested).
	var f_lvl = ForestModelScript.new()
	f_lvl.tree_stock = 500.0
	f_lvl.update_year(50.0, 50.0, 1.0)
	# Pick a maintenance level that produces effectiveness just above 0.15 (level-3 floor) but below 0.30 (level-0).
	# effective_half_sat depends on last_logging_intensity; use partial maintenance.
	var roll_l0 = f_lvl.roll_fire(15.0, 1.0, 0, 0.0)
	var f_lvl3 = ForestModelScript.new()
	f_lvl3.tree_stock = 500.0
	f_lvl3.update_year(50.0, 50.0, 1.0)
	var roll_l3 = f_lvl3.roll_fire(15.0, 1.0, 3, 0.0)
	# At identical maintenance, level 3 should be at least as safe as level 0 (lower threshold).
	h.assert_true("higher fire_level no worse than lower",
		not bool(roll_l3["fire_event"]) or bool(roll_l0["fire_event"]))

	# Logistic growth: at tree_stock < K, stock should grow over multiple seasons absent harvest.
	var f_grow = ForestModelScript.new()
	f_grow.tree_stock = 100.0
	for i in range(5):
		f_grow.update_year(100.0, 100.0, 1.0)  # high sat + high trust -> low logging intensity
	h.assert_gt("forest grows over 5 light-harvest seasons", f_grow.tree_stock, 100.0)

	# Player extract.
	var f_pe = ForestModelScript.new()
	f_pe.tree_stock = 100.0
	var pe = f_pe.apply_player_extract()
	h.assert_close("extract stock_delta=5", 5.0, float(pe["stock_delta"]))
	h.assert_close("extract income=12", 12.0, float(pe["income"]))

	# Hardwood premium = 0 when locked.
	var f_no_hw = ForestModelScript.new()
	f_no_hw.tree_stock = 500.0
	var r_no_hw = f_no_hw.update_year(50.0, 50.0, 1.0)
	h.assert_close("premium_share=0 when hardwood locked", 0.0, float(r_no_hw["premium_share"]))

	# Hardwood premium clamped <= 0.80 when unlocked under stress.
	var f_hw = ForestModelScript.new()
	f_hw.hardwood_unlocked = true
	f_hw.tree_stock = 500.0
	f_hw.prev_income = 10.0
	f_hw.prev_prev_income = 200.0
	var r_hw = f_hw.update_year(0.0, 0.0, 1.0)
	h.assert_in_range("hardwood premium_share clamped [0,0.80]", float(r_hw["premium_share"]), 0.0, 0.80)

	# Breakdown dict completeness.
	h.assert_has("breakdown.base present", r_cache["breakdown"], "base")
	h.assert_has("breakdown.stress_restraint present", r_cache["breakdown"], "stress_restraint")
	h.assert_has("breakdown.final present", r_cache["breakdown"], "final")

	# Logging intensity clamped to MAX_INTENSITY (0.90).
	var f_clamp = ForestModelScript.new()
	f_clamp.tree_stock = 500.0
	var r_clamp = f_clamp.update_year(0.0, 0.0, 1.0, 0, 1.0, 0, 1.0, {"extraction_bias_pp": 12.0, "income_pressure_response_pp": 12.0})
	h.assert_in_range("logging_intensity clamped [0,0.90]", float(r_clamp["logging_intensity"]), 0.0, 0.90)

	return h.end()
