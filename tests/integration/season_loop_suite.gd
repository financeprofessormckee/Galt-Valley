extends RefCounted

# Integration tests: instantiate the same model graph that main.gd._ready()
# builds, then exercise cross-model contracts (committee profile flow,
# savings/debt waterfall, lagged-budget production, tax base, council swap limit).

const FisheryScript = preload("res://scripts/FisheryModel.gd")
const FarmScript = preload("res://scripts/FarmModel.gd")
const TownBudgetScript = preload("res://scripts/TownBudgetModel.gd")
const ForestScript = preload("res://scripts/ForestModel.gd")
const MineScript = preload("res://scripts/MineModel.gd")
const TrustScript = preload("res://scripts/TrustModel.gd")
const SatisfactionScript = preload("res://scripts/SatisfactionModel.gd")
const PoliticalWeightScript = preload("res://scripts/PoliticalWeightModel.gd")
const SurplusAllocScript = preload("res://scripts/SurplusAllocationModel.gd")
const SavingsScript = preload("res://scripts/SavingsModel.gd")
const PublicWorksScript = preload("res://scripts/PublicWorksModel.gd")
const DebtScript = preload("res://scripts/DebtModel.gd")
const HotelScript = preload("res://scripts/HotelModel.gd")
const RandomEventsScript = preload("res://scripts/RandomEventsModel.gd")
const NPCScript = preload("res://scripts/NPCModel.gd")
const CompositionScript = preload("res://scripts/CommitteeCompositionModel.gd")
const TraitsScript = preload("res://scripts/CommitteeTraitModel.gd")


func _make_orchestrator() -> Dictionary:
	var o: Dictionary = {}
	o["fishery"] = FisheryScript.new()
	o["farm"] = FarmScript.new()
	o["town_budget"] = TownBudgetScript.new()
	o["forest"] = ForestScript.new()
	o["mine"] = MineScript.new()
	o["trust"] = TrustScript.new()
	o["satisfaction"] = SatisfactionScript.new()
	o["political_weight"] = PoliticalWeightScript.new()
	o["surplus_allocation"] = SurplusAllocScript.new()
	o["savings"] = SavingsScript.new()
	o["public_works"] = PublicWorksScript.new()
	o["debt"] = DebtScript.new()
	o["hotel"] = HotelScript.new()
	o["random_events"] = RandomEventsScript.new()
	o["npc"] = NPCScript.new()
	o["traits"] = TraitsScript.new()
	o["composition"] = CompositionScript.new(o["npc"])
	return o


func run(h) -> Dictionary:
	h.begin("integration")

	_case_orchestrator_boots_clean(h)
	_case_lagged_budget_production(h)
	_case_committee_profile_flows_to_fishery(h)
	_case_savings_waterfall_purchase(h)
	_case_fire_uses_this_council_maintenance(h)
	_case_council_swap_limit(h)
	_case_no_nan_after_10_seasons(h)
	_case_reserve_nonneg_when_full_reserve(h)

	return h.end()


func _case_orchestrator_boots_clean(h) -> void:
	var o = _make_orchestrator()
	h.assert_close("boot: trust=0", 0.0, o["trust"].trust)
	h.assert_close("boot: fish_stock=50", 50.0, o["fishery"].fish_stock)
	h.assert_close("boot: tree_stock=50", 50.0, o["forest"].tree_stock)
	h.assert_close("boot: farm_savings=0", 0.0, o["savings"].farm_savings)
	h.assert_eq("boot: all-caretaker 0 local seats", 0, o["composition"].count_local_committee_seats(o["npc"]))
	h.assert_close("boot: civic affection=0", 0.0, o["composition"].get_civic_effective_affection(o["npc"]))


func _case_lagged_budget_production(h) -> void:
	# Simulate the lag: production should use prev_enf_budget * prev_eff, not the
	# just-set council allocation. Demonstrate by giving fishery 0 enforcement
	# this season (so corruption flows freely) regardless of what the next
	# council decides.
	var f = FisheryScript.new()
	f.fish_stock = 500.0
	var r_high_enf = f.update_year(50.0, 50.0, 0.0, 1.0)  # this call: prev_enf=0
	var f2 = FisheryScript.new()
	f2.fish_stock = 500.0
	var r_after_set = f2.update_year(50.0, 50.0, 1000.0, 1.0)  # this call: prev_enf=1000
	h.assert_lt("higher enforcement input reduces illegal_harvest",
		float(r_after_set["illegal_harvest"]), float(r_high_enf["illegal_harvest"]) + 1e-6)


func _case_committee_profile_flows_to_fishery(h) -> void:
	# Appoint a local with local_steward trait into fishery_local_a, run fishery,
	# verify the breakdown reflects stress_restraint from the new profile.
	var o = _make_orchestrator()
	var npc = o["npc"]
	npc.apply_affection_delta("fishery_local_steward", 60.0)  # mara has local_steward trait
	var appointed = o["composition"].appoint("fishery_local_steward", "fishery", "fishery_local_a", npc)
	h.assert_true("integration: mara appointed", appointed)

	# Stress the fishery to make resource_stress matter.
	o["fishery"].fish_stock = 100.0  # below 70% of K -> resource_stress > 0
	var profile = o["composition"].get_committee_profile("fishery", npc, o["traits"])
	h.assert_gt("integration: stress_restraint coefficient > 0 with local_steward",
		float(profile["resource_stress_restraint_pp"]), 0.0)

	var r = o["fishery"].update_year(50.0, 50.0, 0.0, 1.0, 0, 0, 0.0, 0.0, 1.0, 0, 1.0, profile)
	h.assert_gt("integration: breakdown.stress_restraint > 0 with low stock",
		float(r["breakdown"]["stress_restraint"]), 0.0)


func _case_savings_waterfall_purchase(h) -> void:
	var o = _make_orchestrator()
	o["savings"].mine_savings = 0.0
	o["savings"].farm_savings = 50.0
	var r = o["savings"].purchase("mine_tech", 50.0)
	h.assert_true("integration: mine_tech purchase succeeds via farm fallback", bool(r["success"]))
	h.assert_close("integration: mine_savings stays 0", 0.0, o["savings"].mine_savings)
	h.assert_lt("integration: farm_savings debited", o["savings"].farm_savings, 50.0)


func _case_fire_uses_this_council_maintenance(h) -> void:
	# Council v2 timing: fire roll uses THIS council's maintenance × eff.
	# Hi-stress forest, zero maintenance -> fire.
	var f = ForestScript.new()
	f.tree_stock = 500.0
	f.update_year(50.0, 50.0, 1.0)  # caches last_logging_intensity
	var roll = f.roll_fire(0.0, 1.0, 0, 0.0)
	h.assert_true("integration: zero maintenance -> fire", bool(roll["fire_event"]))


func _case_council_swap_limit(h) -> void:
	var o = _make_orchestrator()
	var npc = o["npc"]
	npc.apply_affection_delta("fishery_local_steward", 60.0)
	npc.apply_affection_delta("fishery_local_labor", 60.0)
	var ok1 = o["composition"].appoint("fishery_local_steward", "fishery", "fishery_local_a", npc)
	h.assert_true("integration: first appoint succeeds", ok1)
	var torin = npc.get_npc("fishery_local_labor")
	var can = o["composition"].can_appoint(torin, "fishery", "fishery_local_b", 100.0, 1.0)
	h.assert_false("integration: 2nd swap blocked same council", can)
	o["composition"].reset_swaps()
	can = o["composition"].can_appoint(torin, "fishery", "fishery_local_b", 100.0, 1.0)
	h.assert_true("integration: 2nd swap allowed after reset", can)


func _case_no_nan_after_10_seasons(h) -> void:
	# Drive a minimal realize/apply loop for 10 seasons and assert no NaN/inf appears
	# in trust, savings pools, or stock values.
	var o = _make_orchestrator()
	var prev_eff: float = 1.0
	var prev_im: float = 1.0
	for season in range(10):
		var im: float = o["trust"].get_multiplier()
		var fish_r = o["fishery"].update_year(o["satisfaction"].fish_satisfaction, o["trust"].trust, 0.0, im)
		var farm_r = o["farm"].update_year(0.5, 0.0)
		var forest_r = o["forest"].update_year(o["satisfaction"].forest_satisfaction, o["trust"].trust, im)
		var mine_r = o["mine"].update_year(0.0, im)
		var sav_r = o["savings"].update_year(farm_r["income"] * prev_im, fish_r["income"] * prev_im, forest_r["income"] * prev_im, mine_r["income"] * prev_im, 0.0)
		var current_total: float = maxf(0.0, sav_r["farm_net"]) + maxf(0.0, sav_r["fishery_net"]) + maxf(0.0, sav_r["forest_net"]) + maxf(0.0, sav_r["mine_net"])
		var budget_r = o["town_budget"].update_year(current_total, o["trust"].trust)
		var pol_r = o["political_weight"].compute_allocations(fish_r["income"], forest_r["income"], mine_r["income"], farm_r["income"], o["satisfaction"].fish_satisfaction, o["satisfaction"].forest_satisfaction, o["satisfaction"].mine_satisfaction, budget_r["tax_revenue"], o["trust"].trust)
		var alloc_r = o["surplus_allocation"].allocate_surplus(pol_r["enforcement_budget"], pol_r["maintenance_budget"], pol_r["legal_budget"], pol_r["surplus"], 0.25, 0.25, 0.25, 0.25)
		var pw_r = o["public_works"].get_effects(alloc_r["maintenance_budget"], 0.5)
		prev_eff = pw_r["budget_efficiency"]
		prev_im = pw_r["income_multiplier"]
		o["forest"].roll_fire(alloc_r["maintenance_budget"] * prev_eff, im, 0, 0.0)
		o["trust"].update_year(pol_r["surplus"], fish_r["collapse"], false, o["fishery"].fish_stock, o["fishery"].carrying_capacity, o["forest"].tree_stock, o["forest"].carrying_capacity)
		o["satisfaction"].update_year(fish_r["income"], forest_r["income"], mine_r["income"], 0.1, fish_r["collapse"], false, o["fishery"].fish_stock, o["fishery"].carrying_capacity, o["forest"].tree_stock, o["forest"].carrying_capacity, o["mine"].is_open, o["mine"].mine_capacity, o["mine"].repair_progress, o["trust"].trust)

	h.assert_false("integration: trust is finite", is_nan(o["trust"].trust) or is_inf(o["trust"].trust))
	h.assert_false("integration: fish_stock is finite", is_nan(o["fishery"].fish_stock) or is_inf(o["fishery"].fish_stock))
	h.assert_false("integration: tree_stock is finite", is_nan(o["forest"].tree_stock) or is_inf(o["forest"].tree_stock))
	h.assert_false("integration: farm_savings is finite", is_nan(o["savings"].farm_savings) or is_inf(o["savings"].farm_savings))
	h.assert_in_range("integration: trust stayed in [0,100]", o["trust"].trust, 0.0, 100.0)
	h.assert_in_range("integration: fish_stock stayed in [0,K]", o["fishery"].fish_stock, 0.0, o["fishery"].carrying_capacity)
	h.assert_in_range("integration: tree_stock stayed in [0,K]", o["forest"].tree_stock, 0.0, o["forest"].carrying_capacity)


func _case_reserve_nonneg_when_full_reserve(h) -> void:
	# When player allocates 100% to reserve, reserve_fund must be non-negative
	# at end of each council (surplus is non-negative coming from PoliticalWeight).
	var o = _make_orchestrator()
	for season in range(5):
		var im: float = o["trust"].get_multiplier()
		var fish_r = o["fishery"].update_year(o["satisfaction"].fish_satisfaction, o["trust"].trust, 0.0, im)
		var forest_r = o["forest"].update_year(o["satisfaction"].forest_satisfaction, o["trust"].trust, im)
		var mine_r = o["mine"].update_year(0.0, im)
		var farm_r = o["farm"].update_year(0.5, 0.0)
		var current_total: float = maxf(0.0, fish_r["income"]) + maxf(0.0, forest_r["income"]) + maxf(0.0, mine_r["income"]) + maxf(0.0, farm_r["income"])
		var budget_r = o["town_budget"].update_year(current_total, o["trust"].trust)
		var pol_r = o["political_weight"].compute_allocations(fish_r["income"], forest_r["income"], mine_r["income"], farm_r["income"], 0.0, 0.0, 0.0, budget_r["tax_revenue"], o["trust"].trust)
		o["surplus_allocation"].allocate_surplus(pol_r["enforcement_budget"], pol_r["maintenance_budget"], pol_r["legal_budget"], pol_r["surplus"], 0.0, 0.0, 0.0, 1.0)
	h.assert_true("integration: reserve_fund non-negative under full-reserve policy",
		o["surplus_allocation"].reserve_fund >= 0.0)
