extends RefCounted

const PoliticalWeightModelScript = preload("res://scripts/PoliticalWeightModel.gd")

# Satisfaction modifier: raw = sqrt(share) * (1 + 0.5 * (1 - sat/100)).
# At sat=100, modifier = 1.0 (committees match farm). At sat<100, committees get extra weight.


func run(h) -> Dictionary:
	h.begin("political_weight")
	var p = PoliticalWeightModelScript.new()

	# Equal incomes + sat=100 + trust=0 -> max capture (95% to committee_pool), uniform 0.25 weights.
	# committee_pool = 100 * 0.95 = 95; trust_surplus = 5; each committee = 95 * 0.25 = 23.75; surplus = 5 + 23.75 (farm fold) = 28.75.
	var r_eq = p.compute_allocations(100.0, 100.0, 100.0, 100.0, 100.0, 100.0, 100.0, 100.0, 0.0)
	h.assert_close("equal split enforcement_budget=23.75", 23.75, float(r_eq["enforcement_budget"]))
	h.assert_close("equal split maintenance_budget=23.75", 23.75, float(r_eq["maintenance_budget"]))
	h.assert_close("equal split legal_budget=23.75", 23.75, float(r_eq["legal_budget"]))
	h.assert_close("surplus=5 + 23.75 (farm fold)", 28.75, float(r_eq["surplus"]))

	# Conservation of revenue.
	var total = float(r_eq["enforcement_budget"]) + float(r_eq["maintenance_budget"]) + float(r_eq["legal_budget"]) + float(r_eq["surplus"])
	h.assert_close("sum of allocations = tax_revenue", 100.0, total)

	# Trust effect on capture: trust=100 -> capture=0.60, committee_pool=60, trust_surplus=40.
	# Equal weights -> each committee = 15, surplus = 40 + 15 = 55.
	var r_hi = p.compute_allocations(100.0, 100.0, 100.0, 100.0, 100.0, 100.0, 100.0, 100.0, 100.0)
	h.assert_close("trust=100 enforcement=15", 15.0, float(r_hi["enforcement_budget"]))
	h.assert_close("trust=100 surplus=55", 55.0, float(r_hi["surplus"]))
	h.assert_gt("higher trust -> larger surplus", float(r_hi["surplus"]), float(r_eq["surplus"]))

	# Diminishing returns via sqrt: forest/fish weight ratio of incomes (99/1) -> sqrt ~ 9.95,
	# far less than linear 99.
	var r_dim = p.compute_allocations(1.0, 99.0, 99.0, 1.0, 100.0, 100.0, 100.0, 100.0, 0.0)
	var ratio: float = float(r_dim["maintenance_budget"]) / float(r_dim["enforcement_budget"])
	h.assert_lt("sqrt diminishing returns: ratio < linear 99", ratio, 99.0 / 1.0)
	h.assert_gt("but ratio > 1 (forest still dominates)", ratio, 1.0)

	# Minimum 10% floor: tiny sectors still receive at least 10% × committee_pool.
	# fish=10000, others=1, sat=100, trust=0 -> committee_pool=95, fish dominates by sqrt(0.9997) ≈ 0.9999;
	# small sectors at sqrt(0.0001) ≈ 0.01 each. Pre-floor: tiny weights, post-floor 0.10 each.
	# committee_pool * 0.10 = 9.5.
	var r_floor = p.compute_allocations(10000.0, 1.0, 1.0, 1.0, 100.0, 100.0, 100.0, 100.0, 0.0)
	h.assert_true("min_weight floor: maintenance_budget >= 9.5",
		float(r_floor["maintenance_budget"]) >= 9.5 - 1e-3)
	h.assert_true("min_weight floor: legal_budget >= 9.5",
		float(r_floor["legal_budget"]) >= 9.5 - 1e-3)

	# Zero total income -> uniform 0.25 fallback equivalent to equal-share case.
	var r_zero = p.compute_allocations(0.0, 0.0, 0.0, 0.0, 100.0, 100.0, 100.0, 100.0, 0.0)
	h.assert_close("zero income -> uniform 0.25 (enforcement=23.75)", 23.75, float(r_zero["enforcement_budget"]))

	# Low fishery satisfaction increases fishery weight relative to baseline.
	var r_unhappy = p.compute_allocations(100.0, 100.0, 100.0, 100.0, 0.0, 100.0, 100.0, 100.0, 0.0)
	h.assert_gt("low fish_sat increases fishery weight",
		float(r_unhappy["enforcement_budget"]), float(r_eq["enforcement_budget"]))

	# Capture ratio at trust=0: committee_pool / tax_revenue should be 0.95.
	# committee_total = enf + main + legal + (surplus - trust_surplus) where trust_surplus = 5.
	# With sat=100 + equal incomes: committee_total = 23.75 * 3 + (28.75 - 5) = 71.25 + 23.75 = 95. ✓
	var committee_total: float = float(r_eq["enforcement_budget"]) + float(r_eq["maintenance_budget"]) + float(r_eq["legal_budget"]) + (float(r_eq["surplus"]) - 5.0)
	h.assert_close("trust=0 committee_pool=95 (sum incl. farm fold)", 95.0, committee_total)

	# Capture ratio at trust=100: committee_pool / tax_revenue = 0.60.
	# committee_total = 15*3 + (55 - 40) = 45 + 15 = 60.
	var ct_hi: float = float(r_hi["enforcement_budget"]) + float(r_hi["maintenance_budget"]) + float(r_hi["legal_budget"]) + (float(r_hi["surplus"]) - 40.0)
	h.assert_close("trust=100 committee_pool=60", 60.0, ct_hi)

	return h.end()
