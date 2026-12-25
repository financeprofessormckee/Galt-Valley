extends RefCounted

const TrustModelScript = preload("res://scripts/TrustModel.gd")


func run(h) -> Dictionary:
	h.begin("trust")
	var t = TrustModelScript.new()
	h.assert_close("init trust=0", 0.0, t.trust)
	h.assert_close("multiplier=0.5 at trust=0", 0.5, t.get_multiplier())
	t.trust = 100.0
	h.assert_close("multiplier=1.0 at trust=100", 1.0, t.get_multiplier())
	t.trust = 50.0
	h.assert_close("multiplier=0.75 at trust=50", 0.75, t.get_multiplier())

	# Surplus delta: +1 when surplus>0, -1 when surplus<=0.
	var t1 = TrustModelScript.new()
	t1.trust = 50.0
	var r_pos = t1.update_year(10.0, false, false, 500.0, 1000.0, 500.0, 1000.0)
	h.assert_close("surplus_delta=+1 with positive surplus", 1.0, float(r_pos["surplus_delta"]))
	var t1b = TrustModelScript.new()
	t1b.trust = 50.0
	var r_neg = t1b.update_year(0.0, false, false, 500.0, 1000.0, 500.0, 1000.0)
	h.assert_close("surplus_delta=-1 with zero surplus", -1.0, float(r_neg["surplus_delta"]))

	# Collapse and fire deltas.
	var t2 = TrustModelScript.new()
	t2.trust = 50.0
	var r_cf = t2.update_year(10.0, true, true, 500.0, 1000.0, 500.0, 1000.0)
	h.assert_close("collapse_delta=-5", -5.0, float(r_cf["collapse_delta"]))
	h.assert_close("fire_delta=-4", -4.0, float(r_cf["fire_delta"]))

	# Low stock deltas: -2 fish if fish<0.3K; -1 forest if forest<0.3K.
	var t3 = TrustModelScript.new()
	t3.trust = 50.0
	var r_low = t3.update_year(10.0, false, false, 100.0, 1000.0, 100.0, 1000.0)
	h.assert_close("fish_low_delta=-2 when fish<0.3K", -2.0, float(r_low["fish_low_delta"]))
	h.assert_close("forest_low_delta=-1 when forest<0.3K", -1.0, float(r_low["forest_low_delta"]))

	# Ecology delta: +1 when both stocks above 0.7K.
	var t4 = TrustModelScript.new()
	t4.trust = 50.0
	var r_eco = t4.update_year(10.0, false, false, 800.0, 1000.0, 800.0, 1000.0)
	h.assert_close("ecology_delta=+1 when both >0.7K", 1.0, float(r_eco["ecology_delta"]))

	# Mayor delta: clamp(aff,0,100)/100 * 2.0.
	var t5 = TrustModelScript.new()
	t5.trust = 50.0
	var r_m = t5.update_year(10.0, false, false, 500.0, 1000.0, 500.0, 1000.0, 0.0, 100.0)
	h.assert_close("mayor_delta=+2 at aff=100", 2.0, float(r_m["mayor_delta"]))
	var t6 = TrustModelScript.new()
	t6.trust = 50.0
	var r_m2 = t6.update_year(10.0, false, false, 500.0, 1000.0, 500.0, 1000.0, 0.0, 50.0)
	h.assert_close("mayor_delta=+1 at aff=50", 1.0, float(r_m2["mayor_delta"]))

	# Final clamp [0, 100].
	var t_hi = TrustModelScript.new()
	t_hi.trust = 99.0
	t_hi.update_year(10.0, false, false, 800.0, 1000.0, 800.0, 1000.0, 5.0, 100.0)
	h.assert_in_range("trust clamped <=100", t_hi.trust, 0.0, 100.0)
	h.assert_close("trust=100 after big positive deltas", 100.0, t_hi.trust)
	var t_lo = TrustModelScript.new()
	t_lo.trust = 1.0
	t_lo.update_year(0.0, true, true, 0.0, 1000.0, 0.0, 1000.0)
	h.assert_in_range("trust clamped >=0", t_lo.trust, 0.0, 100.0)
	h.assert_close("trust=0 after big negative deltas", 0.0, t_lo.trust)

	# Player action delta.
	var t_pa = TrustModelScript.new()
	t_pa.trust = 50.0
	var ret = t_pa.apply_player_action_delta(5.0)
	h.assert_close("apply_player_action_delta returns delta applied", 5.0, ret)
	h.assert_close("trust=55 after +5 delta", 55.0, t_pa.trust)
	t_pa.apply_player_action_delta(-100.0)
	h.assert_close("trust clamped to 0 after big negative", 0.0, t_pa.trust)

	# Breakdown dict completeness.
	h.assert_has("breakdown has surplus_delta", r_pos, "surplus_delta")
	h.assert_has("breakdown has collapse_delta", r_pos, "collapse_delta")
	h.assert_has("breakdown has mayor_delta", r_pos, "mayor_delta")
	h.assert_has("breakdown has institutional_multiplier", r_pos, "institutional_multiplier")

	return h.end()
