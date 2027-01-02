extends RefCounted

# Save/Load round-trip suite. The critical guard is that state goes through an
# actual JSON string (JSON.stringify -> JSON.parse_string), which coerces every
# number to float — so this catches any int field that a deserialize() forgets to
# cast back to int.

const FisheryModelScript = preload("res://scripts/FisheryModel.gd")
const FarmModelScript = preload("res://scripts/FarmModel.gd")
const ForestModelScript = preload("res://scripts/ForestModel.gd")
const MineModelScript = preload("res://scripts/MineModel.gd")
const TrustModelScript = preload("res://scripts/TrustModel.gd")
const SatisfactionModelScript = preload("res://scripts/SatisfactionModel.gd")
const SavingsModelScript = preload("res://scripts/SavingsModel.gd")
const SurplusAllocationModelScript = preload("res://scripts/SurplusAllocationModel.gd")
const HotelModelScript = preload("res://scripts/HotelModel.gd")
const PublicWorksModelScript = preload("res://scripts/PublicWorksModel.gd")
const RandomEventsModelScript = preload("res://scripts/RandomEventsModel.gd")
const NPCModelScript = preload("res://scripts/NPCModel.gd")
const CommitteeCompositionModelScript = preload("res://scripts/CommitteeCompositionModel.gd")
const ChapterModelScript = preload("res://scripts/ChapterModel.gd")
const Ch0FarmSolvencyScript = preload("res://scripts/chapters/Ch0FarmSolvency.gd")
const SaveGameServiceScript = preload("res://scripts/SaveGameService.gd")


func _json_round_trip(d: Dictionary) -> Dictionary:
	var parsed = JSON.parse_string(JSON.stringify(d))
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


func run(h) -> Dictionary:
	h.begin("saveload")

	# --- Fishery ---
	var fish = FisheryModelScript.new()
	fish.fish_stock = 321.5
	fish.stock_floor = 100.0
	fish.prev_income = 44.0
	fish.prev_prev_income = 40.0
	fish.premium_unlocked = true
	var fish2 = FisheryModelScript.new()
	fish2.deserialize(_json_round_trip(fish.serialize()))
	h.assert_close("fishery fish_stock", 321.5, fish2.fish_stock)
	h.assert_close("fishery stock_floor", 100.0, fish2.stock_floor)
	h.assert_close("fishery prev_income", 44.0, fish2.prev_income)
	h.assert_close("fishery prev_prev_income", 40.0, fish2.prev_prev_income)
	h.assert_true("fishery premium_unlocked", fish2.premium_unlocked)

	# --- Farm (base_yield is mutated by farm_expand purchases) ---
	var farm = FarmModelScript.new()
	farm.soil_fertility = 67.25
	farm.base_yield = 180.0
	var farm2 = FarmModelScript.new()
	farm2.deserialize(_json_round_trip(farm.serialize()))
	h.assert_close("farm soil_fertility", 67.25, farm2.soil_fertility)
	h.assert_close("farm base_yield", 180.0, farm2.base_yield)

	# --- Forest (fire_damage_fraction mutated by lookout) ---
	var forest = ForestModelScript.new()
	forest.tree_stock = 512.0
	forest.fire_damage_fraction = 0.25
	forest.hardwood_unlocked = true
	forest.last_logging_intensity = 0.42
	forest.last_premium_share = 0.3
	var forest2 = ForestModelScript.new()
	forest2.deserialize(_json_round_trip(forest.serialize()))
	h.assert_close("forest tree_stock", 512.0, forest2.tree_stock)
	h.assert_close("forest fire_damage_fraction", 0.25, forest2.fire_damage_fraction)
	h.assert_true("forest hardwood_unlocked", forest2.hardwood_unlocked)
	h.assert_close("forest last_logging_intensity", 0.42, forest2.last_logging_intensity)

	# --- Mine (base_income mutated by mine_expand) ---
	var mine = MineModelScript.new()
	mine.repair_progress = 88.0
	mine.is_open = true
	mine.mine_capacity = 73.0
	mine.base_income = 180.0
	mine.high_grade_unlocked = true
	mine.capacity_ceiling = 70.0
	var mine2 = MineModelScript.new()
	mine2.deserialize(_json_round_trip(mine.serialize()))
	h.assert_close("mine repair_progress", 88.0, mine2.repair_progress)
	h.assert_true("mine is_open", mine2.is_open)
	h.assert_close("mine mine_capacity", 73.0, mine2.mine_capacity)
	h.assert_close("mine base_income", 180.0, mine2.base_income)
	h.assert_true("mine high_grade_unlocked", mine2.high_grade_unlocked)
	h.assert_close("mine capacity_ceiling", 70.0, mine2.capacity_ceiling)
	# Pre-ceiling saves (no capacity_ceiling key) default to uncapped.
	var legacy_mine: Dictionary = _json_round_trip(mine.serialize())
	legacy_mine.erase("capacity_ceiling")
	var mine3 = MineModelScript.new()
	mine3.deserialize(legacy_mine)
	h.assert_close("mine legacy save defaults ceiling 100", 100.0, mine3.capacity_ceiling)

	# --- Trust ---
	var trust = TrustModelScript.new()
	trust.trust = 47.5
	var trust2 = TrustModelScript.new()
	trust2.deserialize(_json_round_trip(trust.serialize()))
	h.assert_close("trust value", 47.5, trust2.trust)

	# --- Satisfaction ---
	var sat = SatisfactionModelScript.new()
	sat.fish_satisfaction = 31.0
	sat.forest_satisfaction = 22.0
	sat.mine_satisfaction = 18.0
	sat.fish_last_income = 12.0
	sat.mine_last_repair = 55.0
	var sat2 = SatisfactionModelScript.new()
	sat2.deserialize(_json_round_trip(sat.serialize()))
	h.assert_close("sat fish", 31.0, sat2.fish_satisfaction)
	h.assert_close("sat forest", 22.0, sat2.forest_satisfaction)
	h.assert_close("sat mine", 18.0, sat2.mine_satisfaction)
	h.assert_close("sat fish_last_income", 12.0, sat2.fish_last_income)
	h.assert_close("sat mine_last_repair", 55.0, sat2.mine_last_repair)

	# --- Savings (24 fields; levels must restore as int) ---
	var sav = SavingsModelScript.new()
	sav.farm_savings = -12.5
	sav.fishery_savings = 30.0
	sav.mine_savings = 5.0
	sav.farm_fert_level = 2
	sav.fishery_gear_level = 3
	sav.mine_safety_level = 1
	sav.mine_expanded = true
	sav.farm_expanded_1 = true
	sav.farm_expanded_2 = true
	sav.high_grade_ore_unlocked = true
	var sav2 = SavingsModelScript.new()
	sav2.deserialize(_json_round_trip(sav.serialize()))
	h.assert_close("savings farm", -12.5, sav2.farm_savings)
	h.assert_close("savings fishery", 30.0, sav2.fishery_savings)
	h.assert_eq("savings farm_fert_level value", 2, sav2.farm_fert_level)
	h.assert_eq("savings fishery_gear_level value", 3, sav2.fishery_gear_level)
	h.assert_true("savings farm_fert_level is int", typeof(sav2.farm_fert_level) == TYPE_INT)
	h.assert_true("savings mine_safety_level is int", typeof(sav2.mine_safety_level) == TYPE_INT)
	h.assert_true("savings mine_expanded", sav2.mine_expanded)
	h.assert_true("savings farm_expanded_2", sav2.farm_expanded_2)
	h.assert_true("savings high_grade_ore_unlocked", sav2.high_grade_ore_unlocked)

	# --- SurplusAllocation ---
	var surp = SurplusAllocationModelScript.new()
	surp.reserve_fund = 123.75
	var surp2 = SurplusAllocationModelScript.new()
	surp2.deserialize(_json_round_trip(surp.serialize()))
	h.assert_close("surplus reserve_fund", 123.75, surp2.reserve_fund)

	# --- Hotel (base_demand mutated by visitor_centre) ---
	var hotel = HotelModelScript.new()
	hotel.tourism_active = true
	hotel.construction_progress = 100.0
	hotel.base_demand = 140.0
	hotel.demand_multiplier = 0.4  # Chapter 3 "Budget Motel" outcome must survive save/load
	hotel.prev_tourism_income = 60.0
	var hotel2 = HotelModelScript.new()
	hotel2.deserialize(_json_round_trip(hotel.serialize()))
	h.assert_true("hotel tourism_active", hotel2.tourism_active)
	h.assert_close("hotel construction_progress", 100.0, hotel2.construction_progress)
	h.assert_close("hotel base_demand", 140.0, hotel2.base_demand)
	h.assert_close("hotel demand_multiplier", 0.4, hotel2.demand_multiplier)
	# Legacy saves (pre-Ch3) lack the key -> must default to 1.0, not zero out tourism income.
	var hotel_legacy = HotelModelScript.new()
	hotel_legacy.deserialize({"tourism_active": true, "construction_progress": 100.0, "base_demand": 120.0})
	h.assert_close("hotel legacy demand_multiplier default", 1.0, hotel_legacy.demand_multiplier)

	# --- PublicWorks ---
	var pw = PublicWorksModelScript.new()
	pw.is_built["nature_trails"] = true
	pw.is_built["community_hall"] = true
	var pw2 = PublicWorksModelScript.new()
	pw2.deserialize(_json_round_trip(pw.serialize()))
	h.assert_true("pw nature_trails", pw2.is_built["nature_trails"])
	h.assert_true("pw community_hall", pw2.is_built["community_hall"])
	h.assert_false("pw town_square (default)", pw2.is_built["town_square"])

	# --- RandomEvents: rng.state determinism through JSON ---
	var re1 = RandomEventsModelScript.new()
	for i in range(5):
		re1.roll_season(i % 4, {"mine_open": true, "hotel_active": true, "year": i})
	var re_saved: Dictionary = _json_round_trip(re1.serialize())
	var expected_next: Dictionary = re1.roll_season(0, {"mine_open": true, "hotel_active": true, "year": 99})
	var re2 = RandomEventsModelScript.new()
	re2.deserialize(re_saved)
	var actual_next: Dictionary = re2.roll_season(0, {"mine_open": true, "hotel_active": true, "year": 99})
	h.assert_eq("random_events deterministic next event", String(expected_next["name"]), String(actual_next["name"]))
	h.assert_eq("random_events history restored size", re1.history.size(), re2.history.size())

	# --- NPC (compact affection + seat round-trip) ---
	var npc = NPCModelScript.new()
	npc.apply_visit("fishery_local_steward")  # +5 affection
	npc.set_seat("fishery_local_steward", "fishery_local_a")
	var npc2 = NPCModelScript.new()
	npc2.deserialize(_json_round_trip(npc.serialize()))
	h.assert_close("npc Clara affection", 5.0, npc2.get_affection("fishery_local_steward"))
	h.assert_eq("npc Clara seat", "fishery_local_a", npc2.get_npc("fishery_local_steward").get("current_seat_id"))
	h.assert_eq("approved roster size", 18, npc2.npcs.size())
	h.assert_eq("Vivian is a developer", "developer", npc2.get_npc("tourism_developer").get("npc_type"))
	h.assert_false("Vivian absent from current local visit menus", npc2.list_locals().has(npc2.get_npc("tourism_developer")))

	# --- CommitteeComposition (seat occupancy round-trip) ---
	var npc_a = NPCModelScript.new()
	var comp = CommitteeCompositionModelScript.new(npc_a)
	comp.seats["fishery"][1]["occupant_npc_id"] = "fishery_local_steward"
	comp._swaps_this_season["fishery"] = true
	var comp2 = CommitteeCompositionModelScript.new(NPCModelScript.new())
	comp2.deserialize(_json_round_trip(comp.serialize()))
	h.assert_eq("composition seat occupant restored", "fishery_local_steward", comp2.get_seats("fishery")[1]["occupant_npc_id"])
	h.assert_true("composition swap flag restored", comp2._swaps_this_season["fishery"])

	# --- Chapter (nested dicts + int casts) ---
	var chap = ChapterModelScript.new()
	chap.start_chapter("farm_solvency", {"local_committee_seats": 0})
	chap.record_event("visit", {"npc_id": "civic_mayor"})
	chap.record_event("investment_purchased", {})
	chap.elapsed_seasons = 2
	chap.flags["farm_saved"] = true
	var chap2 = ChapterModelScript.new()
	chap2.deserialize(_json_round_trip(chap.serialize()))
	h.assert_eq("chapter id", "farm_solvency", chap2.current_chapter_id)
	h.assert_eq("chapter elapsed_seasons value", 2, chap2.elapsed_seasons)
	h.assert_true("chapter elapsed_seasons is int", typeof(chap2.elapsed_seasons) == TYPE_INT)
	h.assert_eq("chapter deadline_seasons value", 4, chap2.deadline_seasons)
	h.assert_true("chapter deadline_seasons is int", typeof(chap2.deadline_seasons) == TYPE_INT)
	h.assert_eq("chapter visits count", 1, int(chap2.event_counts["visits"]))
	h.assert_true("chapter visits is int", typeof(chap2.event_counts["visits"]) == TYPE_INT)
	h.assert_true("chapter mayor visited restored", chap2.npcs_visited.has("civic_mayor"))
	h.assert_true("chapter flag restored", bool(chap2.flags.get("farm_saved", false)))

	# A version-1 save from the old roster retains all mutable NPC state and
	# Chapter 0's mayor-visit objective after role IDs change.
	var old_ids: Array = ["fishery_mara", "fishery_torin", "forest_irela", "forest_dax",
		"mine_oren", "mine_jett", "civic_lyra", "civic_anders"]
	var new_ids: Array = ["fishery_local_steward", "fishery_local_labor", "forest_local_steward",
		"forest_local_growth", "mine_local_technocrat", "mine_local_growth", "civic_mayor", "civic_planner"]
	var old_npc_data: Dictionary = {}
	for i in old_ids.size():
		old_npc_data[old_ids[i]] = {"affection": float(i + 11), "current_seat_id": null}
	old_npc_data["fishery_mara"]["current_seat_id"] = "fishery_local_a"
	var old_save: Dictionary = _json_round_trip({"version": 1, "models": {
		"npc": old_npc_data,
		"composition": {"occupants": {"fishery": {"fishery_local_a": "fishery_mara"},
			"mine": {"mine_local_a": "mine_oren"}}},
		"chapter": {"current_chapter_id": "farm_solvency", "status": "active",
			"npcs_visited": {"civic_lyra": true, "forest_irela": true}},
	}})
	var restored_npc = NPCModelScript.new()
	var restored_models: Dictionary = {
		"fishery": FisheryModelScript.new(), "farm": FarmModelScript.new(),
		"forest": ForestModelScript.new(), "mine": MineModelScript.new(),
		"trust": TrustModelScript.new(), "satisfaction": SatisfactionModelScript.new(),
		"savings": SavingsModelScript.new(), "surplus_allocation": SurplusAllocationModelScript.new(),
		"hotel": HotelModelScript.new(), "public_works": PublicWorksModelScript.new(),
		"random_events": RandomEventsModelScript.new(), "npc": restored_npc,
		"market": preload("res://scripts/MarketModel.gd").new(),
		"composition": CommitteeCompositionModelScript.new(restored_npc),
		"chapter": ChapterModelScript.new(),
	}
	SaveGameServiceScript.apply_models(old_save, restored_models)
	h.assert_close("a save from before prices moved opens at the usual price", 1.0, restored_models["market"].price("fish"))
	for i in old_ids.size():
		h.assert_close("legacy affection migrated " + old_ids[i], float(i + 11),
			restored_npc.get_affection(new_ids[i]))
	h.assert_eq("legacy Clara seat preserved", "fishery_local_a",
		restored_npc.get_npc("fishery_local_steward").get("current_seat_id"))
	h.assert_eq("legacy committee occupant migrated", "fishery_local_steward",
		restored_models["composition"].get_seats("fishery")[1]["occupant_npc_id"])
	h.assert_eq("legacy mine occupant migrated", "mine_local_technocrat",
		restored_models["composition"].get_seats("mine")[1]["occupant_npc_id"])
	h.assert_true("legacy mayor visit migrated", restored_models["chapter"].npcs_visited.has("civic_mayor"))
	h.assert_true("legacy other visit migrated", restored_models["chapter"].npcs_visited.has("forest_local_steward"))
	h.assert_true("Chapter 0 mayor objective retained", Ch0FarmSolvencyScript.mayor_visited(restored_models["chapter"]))
	h.assert_true("parsed legacy save unchanged", old_save["models"]["npc"].has("civic_lyra"))
	var current_npc = NPCModelScript.new()
	current_npc.deserialize(_json_round_trip(restored_npc.serialize()))
	h.assert_close("migrated state survives new save", 17.0, current_npc.get_affection("civic_mayor"))

	return h.end()
