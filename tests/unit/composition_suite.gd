extends RefCounted

const NPCModelScript = preload("res://scripts/NPCModel.gd")
const CompositionScript = preload("res://scripts/CommitteeCompositionModel.gd")
const TraitsScript = preload("res://scripts/CommitteeTraitModel.gd")


func run(h) -> Dictionary:
	h.begin("composition")
	var npc = NPCModelScript.new()
	var c = CompositionScript.new(npc)
	var traits = TraitsScript.new()

	# Initial state: every seat caretaker-held.
	h.assert_eq("0 local seats at start", 0, c.count_local_committee_seats(npc))
	h.assert_close("fishery effective_affection=0 (caretakers)", 0.0, c.get_effective_affection("fishery", npc))
	h.assert_close("forest effective_affection=0 (caretakers)", 0.0, c.get_effective_affection("forest", npc))
	h.assert_close("mine effective_affection=0 (caretakers)", 0.0, c.get_effective_affection("mine", npc))

	# Seat unlock thresholds. Town-trust gate removed (2026-06): local seats are no longer
	# trust-gated (affection >= 60 in can_appoint is the earned cost); the chair still needs env >= 60.
	var seats_fish = c.get_seats("fishery")
	var local_a = seats_fish[1]  # first_local rule
	var local_b = seats_fish[2]  # second_local rule
	var chair  = seats_fish[0]   # home_rule rule
	h.assert_true("first_local unlocked regardless of trust", c.is_seat_unlocked(local_a, 0.0, 0.0))
	h.assert_true("second_local unlocked regardless of trust", c.is_seat_unlocked(local_b, 0.0, 0.0))
	h.assert_false("home_rule locked at env<0.60 even at high trust", c.is_seat_unlocked(chair, 100.0, 0.5))
	h.assert_true("home_rule unlocked at env>=0.60 regardless of trust", c.is_seat_unlocked(chair, 0.0, 0.60))

	# env_score = 0.5 * (fish/K + tree/K).
	h.assert_close("env_score at half capacity = 0.5", 0.5, c.env_score(500.0, 1000.0, 500.0, 1000.0))
	h.assert_close("env_score full = 1.0", 1.0, c.env_score(1000.0, 1000.0, 1000.0, 1000.0))

	# can_appoint requires affection>=60 and local npc_type and committee eligibility.
	var mara = npc.get_npc("fishery_local_steward")
	# mara starts at affection=0 -> can't appoint.
	h.assert_false("can_appoint blocked at aff<60", c.can_appoint(mara, "fishery", "fishery_local_a", 100.0, 1.0))
	# Boost mara to 60.
	npc.apply_affection_delta("fishery_local_steward", 60.0)
	mara = npc.get_npc("fishery_local_steward")
	h.assert_true("can_appoint OK at aff=60 and unlocked seat", c.can_appoint(mara, "fishery", "fishery_local_a", 100.0, 1.0))
	# Wrong committee eligibility blocks (mara is fishery-only).
	h.assert_false("can_appoint blocks mara on forest committee", c.can_appoint(mara, "forest", "forest_local_a", 100.0, 1.0))

	# appoint swaps occupant, increments local seat count, sets swap flag.
	var appointed = c.appoint("fishery_local_steward", "fishery", "fishery_local_a", npc)
	h.assert_true("appoint returned true", appointed)
	h.assert_eq("1 local seat after appoint", 1, c.count_local_committee_seats(npc))
	# Effective_affection now weighted average of seated NPCs: caretakers (aff=0) at weights 2.0 and 1.0, mara at weight 1.0 (aff=60).
	# total_weight=4.0; weighted_sum = 2*0 + 1*60 + 1*0 = 60; avg = 60/4 = 15.
	h.assert_close("fishery effective_affection = 15", 15.0, c.get_effective_affection("fishery", npc))

	# 1-swap-per-committee-per-council enforced.
	npc.apply_affection_delta("fishery_local_labor", 60.0)
	var torin = npc.get_npc("fishery_local_labor")
	h.assert_false("can_appoint blocked by swap-this-season flag",
		c.can_appoint(torin, "fishery", "fishery_local_b", 100.0, 1.0))
	c.reset_swaps()
	h.assert_true("can_appoint allowed after reset_swaps",
		c.can_appoint(torin, "fishery", "fishery_local_b", 100.0, 1.0))

	# get_committee_profile: weighted-average trait effects with chair_weight=2.0.
	# Fresh setup: appoint mara (local_steward, extraction_bias_pp=-1.0) to fishery_local_a.
	# Chair seat still caretaker (distant_caretaker+mandate_fulfiller -> extraction_bias=3+4=7).
	# Other local_b caretaker -> same 7.
	# Weighted: (2*7 + 1*-1 + 1*7) / 4 = (14 - 1 + 7) / 4 = 20/4 = 5.0
	var npc2 = NPCModelScript.new()
	var c2 = CompositionScript.new(npc2)
	npc2.apply_affection_delta("fishery_local_steward", 60.0)
	c2.appoint("fishery_local_steward", "fishery", "fishery_local_a", npc2)
	var profile = c2.get_committee_profile("fishery", npc2, traits)
	h.assert_close("profile.extraction_bias_pp weighted avg = 5.0", 5.0, float(profile["extraction_bias_pp"]))

	# Profile caps clamp.
	# resource_stress_restraint_pp capped at 16; if all 3 seats local_steward (12.0 each), avg = 12, under cap. Fine.
	# Test cap: appoint two locals with local_steward (12), chair still 0; (2*0 + 1*12 + 1*12)/4 = 6.
	h.assert_in_range("profile.resource_stress_restraint_pp in cap [0,16]",
		float(profile["resource_stress_restraint_pp"]), 0.0, 16.0)

	# civic effective affection: average of civic-eligible locals.
	var npc3 = NPCModelScript.new()
	npc3.apply_affection_delta("civic_mayor", 80.0)
	npc3.apply_affection_delta("civic_planner", 40.0)
	var c3 = CompositionScript.new(npc3)
	h.assert_close("civic effective_affection avg = 60", 60.0, c3.get_civic_effective_affection(npc3))

	# get_seated_npc_ids returns occupants.
	var seated = c.get_seated_npc_ids("fishery")
	h.assert_true("seated has mara", "fishery_local_steward" in seated)
	h.assert_true("seated has caretaker_chair", "fishery_caretaker_chair" in seated)

	return h.end()
