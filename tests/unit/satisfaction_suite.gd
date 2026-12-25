extends RefCounted

const SatisfactionModelScript = preload("res://scripts/SatisfactionModel.gd")

# SatisfactionModel.update_year signature:
# (fish_income, forest_income, mine_income, tax_rate,
#  fish_collapsed, fire_triggered,
#  fish_stock, fish_capacity, forest_stock, forest_capacity,
#  mine_open, mine_capacity, repair_progress, trust,
#  community_hall_bonus=false)


func run(h) -> Dictionary:
	h.begin("satisfaction")
	var s = SatisfactionModelScript.new()
	h.assert_close("init fish_sat=0", 0.0, s.fish_satisfaction)
	h.assert_close("init forest_sat=0", 0.0, s.forest_satisfaction)
	h.assert_close("init mine_sat=0", 0.0, s.mine_satisfaction)

	# Trust component: +1 above 60, -1 below 40, 0 between.
	var s1 = SatisfactionModelScript.new()
	s1.fish_satisfaction = 0.0
	s1.fish_last_income = 50.0
	var r1 = s1.update_year(50.0, 50.0, 50.0, 0.0, false, false, 800.0, 1000.0, 800.0, 1000.0, true, 100.0, 100.0, 70.0)
	h.assert_close("fish trust_component=+1 at trust=70", 1.0, float(r1["fish_bd"]["trust"]))

	# Trust component -1 at low trust.
	var s2 = SatisfactionModelScript.new()
	s2.fish_satisfaction = 50.0
	s2.fish_last_income = 50.0
	var r2 = s2.update_year(50.0, 50.0, 50.0, 0.0, false, false, 800.0, 1000.0, 800.0, 1000.0, true, 100.0, 100.0, 30.0)
	h.assert_close("fish trust_component=-1 at trust=30", -1.0, float(r2["fish_bd"]["trust"]))

	# Trust component 0 between thresholds.
	var s3 = SatisfactionModelScript.new()
	s3.fish_satisfaction = 50.0
	s3.fish_last_income = 50.0
	var r3 = s3.update_year(50.0, 50.0, 50.0, 0.0, false, false, 800.0, 1000.0, 800.0, 1000.0, true, 100.0, 100.0, 50.0)
	h.assert_close("fish trust_component=0 at trust=50", 0.0, float(r3["fish_bd"]["trust"]))

	# Collapse shock: -6 on fish_bd.
	var s4 = SatisfactionModelScript.new()
	s4.fish_satisfaction = 50.0
	s4.fish_last_income = 50.0
	var r4 = s4.update_year(50.0, 50.0, 50.0, 0.0, true, false, 50.0, 1000.0, 800.0, 1000.0, true, 100.0, 100.0, 50.0)
	h.assert_close("fish shock=-6 on collapse", -6.0, float(r4["fish_bd"]["shock"]))

	# Fire shock = 0 without fire, and community_hall bonus surfaces as hall=3.
	var s5 = SatisfactionModelScript.new()
	s5.forest_satisfaction = 50.0
	var r5 = s5.update_year(50.0, 50.0, 50.0, 0.0, false, false, 800.0, 1000.0, 800.0, 1000.0, true, 100.0, 100.0, 50.0)
	h.assert_close("forest shock=0 without fire", 0.0, float(r5["forest_bd"]["shock"]))
	var s5b = SatisfactionModelScript.new()
	s5b.forest_satisfaction = 50.0
	var r5b = s5b.update_year(50.0, 50.0, 50.0, 0.0, false, false, 800.0, 1000.0, 800.0, 1000.0, true, 100.0, 100.0, 50.0, true)
	h.assert_close("hall bonus=+3 community_hall_bonus", 3.0, float(r5b["forest_bd"]["hall"]))

	# Sustainability penalties: fish<40% capacity -> -2, fish<20% -> -3 additional (total -5).
	var s6 = SatisfactionModelScript.new()
	s6.fish_satisfaction = 50.0
	s6.fish_last_income = 0.0
	var r6 = s6.update_year(0.0, 0.0, 0.0, 0.0, false, false, 100.0, 1000.0, 800.0, 1000.0, true, 100.0, 100.0, 50.0)
	h.assert_close("fish sustain=-5 at stock<20%", -5.0, float(r6["fish_bd"]["sustain"]))

	# Mine pre-open uses repair progress delta, not income.
	var s7 = SatisfactionModelScript.new()
	s7.mine_satisfaction = 0.0
	s7.mine_last_repair = 0.0
	var r7 = s7.update_year(0.0, 0.0, 0.0, 0.0, false, false, 800.0, 1000.0, 800.0, 1000.0, false, 0.0, 30.0, 50.0)
	h.assert_close("mine income_component = 30 * 0.1 = 3 from progress delta", 3.0, float(r7["mine_bd"]["income"]))
	h.assert_close("mine shock=0 when progress increasing", 0.0, float(r7["mine_bd"]["shock"]))

	# Mine pre-open stalled: -2 shock when progress doesn't move.
	var s8 = SatisfactionModelScript.new()
	s8.mine_satisfaction = 50.0
	s8.mine_last_repair = 50.0
	var r8 = s8.update_year(0.0, 0.0, 0.0, 0.0, false, false, 800.0, 1000.0, 800.0, 1000.0, false, 0.0, 50.0, 50.0)
	h.assert_close("mine shock=-2 when progress stalled", -2.0, float(r8["mine_bd"]["shock"]))

	# Per-sector independence: all three move with positive income at high trust.
	var s9 = SatisfactionModelScript.new()
	s9.fish_satisfaction = 0.0
	s9.forest_satisfaction = 0.0
	s9.mine_satisfaction = 0.0
	s9.update_year(100.0, 100.0, 100.0, 0.0, false, false, 800.0, 1000.0, 800.0, 1000.0, true, 100.0, 100.0, 100.0)
	h.assert_gt("fish_sat grew", s9.fish_satisfaction, 0.0)
	h.assert_gt("forest_sat grew", s9.forest_satisfaction, 0.0)
	h.assert_gt("mine_sat grew", s9.mine_satisfaction, 0.0)

	# Mean reversion toward 50.
	var s10 = SatisfactionModelScript.new()
	s10.fish_satisfaction = 0.0
	var r10 = s10.update_year(0.0, 0.0, 0.0, 0.0, false, false, 800.0, 1000.0, 800.0, 1000.0, true, 100.0, 100.0, 50.0)
	h.assert_close("mean_reversion = (50-0)*0.03 = 1.5", 1.5, float(r10["fish_bd"]["reversion"]))

	return h.end()
