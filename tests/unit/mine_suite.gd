extends RefCounted

const MineModelScript = preload("res://scripts/MineModel.gd")


func run(h) -> Dictionary:
	h.begin("mine")
	var m = MineModelScript.new()
	h.assert_false("init not open", m.is_open)
	h.assert_close("init repair_progress=0", 0.0, m.repair_progress)
	h.assert_close("init mine_capacity=0", 0.0, m.mine_capacity)

	# Pre-open: repair_progress accumulates from legal_budget * institutional_multiplier * 0.3.
	var m_repair = MineModelScript.new()
	var r1 = m_repair.update_year(100.0, 1.0)
	h.assert_close("repair: 100 budget * 1.0 inst * 0.3 efficiency = 30",
		30.0, float(r_get(r1, "repair_progress")))
	h.assert_false("still closed after one update", bool(r1["is_open"]))

	# Repair completes when progress hits 100; mine opens with capacity 100.
	var m_open = MineModelScript.new()
	var r_open: Dictionary = {}
	for i in range(4):
		r_open = m_open.update_year(100.0, 1.0)
	h.assert_true("mine opens after sufficient repair", bool(r_open["is_open"]))
	h.assert_close("post-open capacity=100", 100.0, m_open.mine_capacity, 1e-3)

	# Institutional multiplier scales repair.
	var m_half = MineModelScript.new()
	m_half.update_year(100.0, 0.5)  # half institutional efficiency
	h.assert_close("institutional_multiplier scales repair: 100*0.5*0.3=15",
		15.0, m_half.repair_progress)

	# Post-open: capacity depreciates each season, partially offset by internal maintenance.
	# DEPRECIATION_RATE=4 with safety_level=0 -> max(2.5, 4-0) = 4; maintenance_sensitivity=0.5; current_efficiency=0.5+0 = 0.5.
	# capacity 100 -> 96 after depreciation, then maintenance: gap=4, spending=4*0.5=2, recovered=2*0.5=1 -> 97.
	var m_post = MineModelScript.new()
	m_post.is_open = true
	m_post.mine_capacity = 100.0
	var rp1 = m_post.update_year(0.0, 1.0)
	h.assert_close("post-open one season: 100 -> 97", 97.0, float(rp1["mine_capacity"]))

	# Income formula: base_income(150) × cap/100 − maintenance_spending.
	# At cap=100 entering, depreciates to 96, gap=4, spending=2, base*0.96 = 144, income = 144 - 2 = 142... wait
	# Actually: capacity at depreciation = 96; then maintenance restores to 97; income = base * (mine_capacity/100) = 150 * 0.97 = 145.5
	# gross = 145.5 (no premium); income = max(gross - spending, 0) = 145.5 - 2 = 143.5
	h.assert_close("post-open income formula", 143.5, float(rp1["income"]), 0.01)

	# Player extract gated on is_open.
	var m_pe_closed = MineModelScript.new()
	var pe_c = m_pe_closed.apply_player_extract()
	h.assert_close("player extract returns 0 when closed", 0.0, float(pe_c["stock_delta"]))
	var m_pe_open = MineModelScript.new()
	m_pe_open.is_open = true
	m_pe_open.mine_capacity = 50.0
	var pe_o = m_pe_open.apply_player_extract()
	h.assert_close("player extract amount=2 when open", 2.0, float(pe_o["stock_delta"]))
	h.assert_close("player extract income=25 when open", 25.0, float(pe_o["income"]))

	# Premium share = 0 when high_grade not unlocked.
	var m_no_hg = MineModelScript.new()
	m_no_hg.is_open = true
	m_no_hg.mine_capacity = 100.0
	var r_no_hg = m_no_hg.update_year(0.0, 1.0)
	h.assert_close("premium_share=0 when high_grade locked", 0.0, float(r_no_hg["premium_share"]))

	# Premium share clamped to [0, 0.80] when unlocked with high pressure.
	var m_hg = MineModelScript.new()
	m_hg.is_open = true
	m_hg.mine_capacity = 100.0
	m_hg.high_grade_unlocked = true
	m_hg.prev_income = 10.0
	m_hg.prev_prev_income = 200.0
	var r_hg = m_hg.update_year(0.0, 1.0, 0, 0, 0, 0.0, 0.0)
	h.assert_in_range("high-grade premium_share [0,0.80]", float(r_hg["premium_share"]), 0.0, 0.80)

	# Mine income never negative.
	var m_drained = MineModelScript.new()
	m_drained.is_open = true
	m_drained.mine_capacity = 1.0
	var r_drain = m_drained.update_year(0.0, 1.0)
	h.assert_true("income non-negative", float(r_drain["income"]) >= 0.0)

	# --- capacity_ceiling / apply_shoestring (Chapter 2 fail-forward) ---

	# Default ceiling 100 is a no-op: same trajectory as the pre-ceiling model.
	h.assert_close("default capacity_ceiling=100", 100.0, m.capacity_ceiling)

	# apply_shoestring on a closed mine: opens at the ceiling.
	var m_shoe = MineModelScript.new()
	m_shoe.repair_progress = 30.0
	m_shoe.apply_shoestring(40.0)
	h.assert_true("shoestring opens the mine", m_shoe.is_open)
	h.assert_close("shoestring repair pinned to 100", 100.0, m_shoe.repair_progress)
	h.assert_close("shoestring capacity = ceiling", 40.0, m_shoe.mine_capacity)
	h.assert_close("shoestring ceiling stored", 40.0, m_shoe.capacity_ceiling)

	# Maintenance targets the ceiling, not 100: capacity never climbs above it, and
	# maintenance spending is not wasted chasing the unreachable 100 target.
	var r_shoe: Dictionary = {}
	for i in range(10):
		r_shoe = m_shoe.update_year(0.0, 1.0)
		h.assert_true("shoestring capacity <= ceiling (season %d)" % i, float(r_shoe["mine_capacity"]) <= 40.0 + 1e-6)
	# Equilibrium mirrors the uncapped mine's near-target dynamics: depreciation 4 vs
	# gap-driven recovery, so capacity settles a few points below the ceiling, not at 0.
	h.assert_in_range("shoestring capacity settles near ceiling", float(r_shoe["mine_capacity"]), 25.0, 40.0)
	h.assert_true("shoestring income positive", float(r_shoe["income"]) > 0.0)

	# apply_shoestring on an already-open mine caps capacity down.
	var m_cap = MineModelScript.new()
	m_cap.is_open = true
	m_cap.mine_capacity = 90.0
	m_cap.apply_shoestring(70.0)
	h.assert_close("scaled-back caps existing capacity", 70.0, m_cap.mine_capacity)

	# Ceiling survives the open-trigger path: repair completing opens at min(100, ceiling).
	var m_late = MineModelScript.new()
	m_late.capacity_ceiling = 70.0
	for i in range(4):
		m_late.update_year(100.0, 1.0)
	h.assert_true("capped mine still opens via repair", m_late.is_open)
	h.assert_close("open-trigger respects ceiling", 70.0, m_late.mine_capacity)

	return h.end()


func r_get(d: Dictionary, key: String):
	return d.get(key, null)
