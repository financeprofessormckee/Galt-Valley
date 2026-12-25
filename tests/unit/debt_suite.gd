extends RefCounted

const DebtModelScript = preload("res://scripts/DebtModel.gd")


func run(h) -> Dictionary:
	h.begin("debt")
	var d = DebtModelScript.new()

	# All positive: no interest, no trust/sat penalties.
	var r_clean = d.apply_debt(10.0, 10.0, 10.0, 10.0, 10.0)
	h.assert_close("no interest when all positive (farm)", 0.0, float(r_clean["farm_interest"]))
	h.assert_close("no interest when all positive (fishery)", 0.0, float(r_clean["fishery_interest"]))
	h.assert_close("no interest when all positive (town)", 0.0, float(r_clean["town_interest"]))
	h.assert_close("no trust delta when all positive", 0.0, float(r_clean["trust_delta"]))

	# Single sector negative: -1 trust delta, sector-specific sat delta (or 0 for farm/town).
	var r_farm = d.apply_debt(-100.0, 10.0, 10.0, 10.0, 10.0)
	h.assert_close("farm interest = -100 * 0.15 = -15", -15.0, float(r_farm["farm_interest"]))
	h.assert_close("trust_delta=-1 from one negative pool", -1.0, float(r_farm["trust_delta"]))
	h.assert_close("farm pool does not produce sat delta (private)", 0.0, float(r_farm["fish_sat_delta"]))

	var r_fish = d.apply_debt(10.0, -100.0, 10.0, 10.0, 10.0)
	h.assert_close("fishery interest = -15", -15.0, float(r_fish["fishery_interest"]))
	h.assert_close("trust_delta=-1 for fishery debt", -1.0, float(r_fish["trust_delta"]))
	h.assert_close("fish_sat_delta=-2 for fishery debt", -2.0, float(r_fish["fish_sat_delta"]))

	var r_forest = d.apply_debt(10.0, 10.0, -100.0, 10.0, 10.0)
	h.assert_close("forest_sat_delta=-2 for forest debt", -2.0, float(r_forest["forest_sat_delta"]))

	var r_mine = d.apply_debt(10.0, 10.0, 10.0, -100.0, 10.0)
	h.assert_close("mine_sat_delta=-2 for mine debt", -2.0, float(r_mine["mine_sat_delta"]))

	# All five negative: trust_delta = -5, all three public-sector sat deltas = -2.
	var r_all = d.apply_debt(-100.0, -100.0, -100.0, -100.0, -100.0)
	h.assert_close("trust_delta=-5 when all 5 pools negative", -5.0, float(r_all["trust_delta"]))
	h.assert_close("town_interest=-15", -15.0, float(r_all["town_interest"]))

	# Boundary: exactly 0 is not "negative" — no interest charged.
	var r_zero = d.apply_debt(0.0, 0.0, 0.0, 0.0, 0.0)
	h.assert_close("no interest at exactly 0 (farm)", 0.0, float(r_zero["farm_interest"]))
	h.assert_close("no trust_delta at exactly 0", 0.0, float(r_zero["trust_delta"]))

	# Interest sign: always negative (debt subtracts).
	var r_signs = d.apply_debt(-1.0, -1.0, -1.0, -1.0, -1.0)
	h.assert_lt("farm_interest negative", float(r_signs["farm_interest"]), 0.0)
	h.assert_lt("town_interest negative", float(r_signs["town_interest"]), 0.0)

	# Interest scales linearly with debt magnitude.
	var r_2x = d.apply_debt(-200.0, 0.0, 0.0, 0.0, 0.0)
	h.assert_close("interest scales linearly: -200 -> -30", -30.0, float(r_2x["farm_interest"]))

	return h.end()
