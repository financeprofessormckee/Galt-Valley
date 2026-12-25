extends RefCounted

const SavingsModelScript = preload("res://scripts/SavingsModel.gd")


func run(h) -> Dictionary:
	h.begin("savings")
	var s = SavingsModelScript.new()
	h.assert_close("init farm_savings=0", 0.0, s.farm_savings)
	h.assert_close("init fishery_savings=0", 0.0, s.fishery_savings)

	# Net income adds to each pool; no graft at affection=0 if balance was negative before adding,
	# but graft only applies to positive balances (maxf(0, balance)).
	var s_net = SavingsModelScript.new()
	var r_net = s_net.update_year(50.0, 50.0, 50.0, 50.0, 0.0)
	h.assert_close("farm_net=50 (no maintenance)", 50.0, float(r_net["farm_net"]))
	h.assert_close("farm_savings after one season = 50", 50.0, s_net.farm_savings)
	# With affection=0, leak = 5% of positive balance.
	# fishery_savings = 50, leak = 50 * 0.05 = 2.5, post-leak = 47.5
	h.assert_close("fishery_leak at aff=0 = 5% of 50 = 2.5", 2.5, float(r_net["fishery_leak"]))
	h.assert_close("fishery_savings post-leak = 47.5", 47.5, s_net.fishery_savings)

	# At affection=100, leak = 0.
	var s_aff = SavingsModelScript.new()
	var r_aff = s_aff.update_year(50.0, 50.0, 50.0, 50.0, 0.0, 100.0, 100.0, 100.0)
	h.assert_close("fishery_leak=0 at aff=100", 0.0, float(r_aff["fishery_leak"]))

	# Leak only applies to positive balances.
	var s_neg = SavingsModelScript.new()
	s_neg.fishery_savings = -50.0
	var r_neg = s_neg.update_year(0.0, 0.0, 0.0, 0.0, 0.0)
	h.assert_close("no leak on negative fishery balance", 0.0, float(r_neg["fishery_leak"]))

	# OpEx maintenance subtracts from gross.
	var s_op = SavingsModelScript.new()
	s_op.fishery_hab_level = 2  # 2 * 2.0 = 4.0/season
	var r_op = s_op.update_year(0.0, 20.0, 0.0, 0.0)
	h.assert_close("fishery_maintenance=4 from hab_level=2", 4.0, float(r_op["fishery_maintenance"]))
	h.assert_close("fishery_net=20-4=16", 16.0, float(r_op["fishery_net"]))

	# Trust-tier cost discounts: 100% / 85% / 70%.
	var s_cost = SavingsModelScript.new()
	h.assert_close("cost at trust=50 = base", 12.0, s_cost.get_cost(12.0, 50.0))
	h.assert_close("cost at trust=65 = 85% of base", 10.2, s_cost.get_cost(12.0, 65.0))
	h.assert_close("cost at trust=80 = 70% of base", 8.4, s_cost.get_cost(12.0, 80.0))
	# Affection discount stacks multiplicatively (20% max at aff=100).
	h.assert_close("cost at trust=80 + aff=100 = 70% * 80%", 12.0 * 0.70 * 0.80, s_cost.get_cost(12.0, 80.0, 100.0))

	# Farm-only investment (soil_restore) debits farm_savings directly.
	var s_buy = SavingsModelScript.new()
	s_buy.farm_savings = 50.0
	var r_buy = s_buy.purchase("soil_restore", 50.0)
	h.assert_true("soil_restore succeeds with enough farm_savings", bool(r_buy["success"]))
	h.assert_close("farm_savings debited 12", 50.0 - 12.0, s_buy.farm_savings)
	h.assert_close("soil_restore effect=20", 20.0, float(r_buy["effect"]))

	# Public-sector purchase waterfalls from sector pool to farm fallback.
	var s_wf = SavingsModelScript.new()
	s_wf.mine_savings = 0.0
	s_wf.farm_savings = 50.0
	var r_wf = s_wf.purchase("mine_permit", 50.0)
	h.assert_true("mine_permit succeeds via farm fallback", bool(r_wf["success"]))
	h.assert_close("mine_savings still 0 (no surplus to deduct from)", 0.0, s_wf.mine_savings)
	h.assert_close("farm_savings drained for mine_permit cost", 38.0, s_wf.farm_savings)

	# Purchase fails when neither pool covers cost.
	var s_no = SavingsModelScript.new()
	s_no.farm_savings = 1.0
	var r_no = s_no.purchase("mine_permit", 50.0)
	h.assert_false("purchase fails without funds", bool(r_no["success"]))
	h.assert_close("farm_savings unchanged on failed purchase", 1.0, s_no.farm_savings)

	# can_afford alignment with purchase deductions.
	var s_ca = SavingsModelScript.new()
	s_ca.farm_savings = 12.0
	h.assert_true("can_afford soil_restore at exact cost", s_ca.can_afford("soil_restore", 50.0))
	s_ca.farm_savings = 11.99
	h.assert_false("cannot afford soil_restore one cent short", s_ca.can_afford("soil_restore", 50.0))

	# Level-capped investments stop at level 3.
	var s_lvl = SavingsModelScript.new()
	s_lvl.farm_savings = 1000.0
	for i in range(5):
		s_lvl.purchase("farm_fert", 50.0)
	h.assert_eq("farm_fert_level capped at 3", 3, s_lvl.farm_fert_level)

	# One-shot flag investments only succeed once.
	var s_one = SavingsModelScript.new()
	s_one.farm_savings = 1000.0
	var r1 = s_one.purchase("specialty_crop", 50.0)
	var r2 = s_one.purchase("specialty_crop", 50.0)
	h.assert_true("specialty_crop first purchase succeeds", bool(r1["success"]))
	h.assert_false("specialty_crop second purchase fails", bool(r2["success"]))
	h.assert_true("specialty_crop_unlocked flag set", s_one.specialty_crop_unlocked)

	# UPGRADE_REP routes sector-to-committee mapping.
	h.assert_eq("UPGRADE_REP fishery_hab -> fishery", "fishery", String(SavingsModelScript.UPGRADE_REP["fishery_hab"]))
	h.assert_eq("UPGRADE_REP forest_seed -> forest", "forest", String(SavingsModelScript.UPGRADE_REP["forest_seed"]))
	h.assert_eq("UPGRADE_REP mine_tech -> mine", "mine", String(SavingsModelScript.UPGRADE_REP["mine_tech"]))

	# farm_expand_2 gated on farm_expand_1.
	var s_chain = SavingsModelScript.new()
	s_chain.farm_savings = 200.0
	var r_e2_blocked = s_chain.purchase("farm_expand_2", 50.0)
	h.assert_false("farm_expand_2 blocked without expand_1", bool(r_e2_blocked["success"]))
	s_chain.purchase("farm_expand_1", 50.0)
	var r_e2_ok = s_chain.purchase("farm_expand_2", 50.0)
	h.assert_true("farm_expand_2 succeeds after expand_1", bool(r_e2_ok["success"]))

	return h.end()
