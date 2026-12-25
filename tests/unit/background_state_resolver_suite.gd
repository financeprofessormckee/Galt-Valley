extends RefCounted

const ResolverScript = preload("res://scripts/ui/BackgroundStateResolver.gd")


func run(h) -> Dictionary:
	h.begin("background_state_resolver")
	_case_global(h)
	_case_farm(h)
	_case_fishery(h)
	_case_forest(h)
	_case_mine(h)
	_case_town(h)
	_case_tourism(h)
	_case_hotel_phase(h)
	_case_pure_and_unknown(h)
	return h.end()


func _base() -> Dictionary:
	return {
		"trust": 40.0,
		"fish_ratio": 0.50,
		"forest_ratio": 0.50,
		"all_savings_nonneg": true,
		"public_works_built": 0,
		"soil_fertility": 40.0,
		"farm_savings": 0.0,
		"farm_expanded": false,
		"specialty_crop": false,
		"fishery_upgrade_levels": 0,
		"fishery_hatchery": false,
		"forest_upgrade_levels": 0,
		"forest_lookout": false,
		"fire_last_season": false,
		"mine_open": false,
		"mine_repair": 60.0,
		"mine_capacity": 0.0,
		"mine_shoestring": false,
		"mine_scaled_back": false,
		"charter_revoked": false,
		"hotel_active": false,
		"hotel_construction": 60.0,
		"env_quality": 0.45,
		"hotel_budget_motel": false,
		"hotel_eco_resort": false,
		"visitor_centre": false,
	}


func _case_global(h) -> void:
	var s := _base()
	h.assert_eq("global recovering at lower boundaries", "recovering", ResolverScript.resolve("global", s))
	s.trust = 24.99
	h.assert_eq("global distressed below trust 25", "distressed", ResolverScript.resolve("global", s))
	s = _base(); s.fish_ratio = 0.2999
	h.assert_eq("global distressed below fish 30 percent", "distressed", ResolverScript.resolve("global", s))
	s = _base(); s.forest_ratio = 0.2999
	h.assert_eq("global distressed below forest 30 percent", "distressed", ResolverScript.resolve("global", s))
	s = _base(); s.charter_revoked = true
	h.assert_eq("global distressed after charter revocation", "distressed", ResolverScript.resolve("global", s))
	s = _base(); s.trust = 60.0; s.fish_ratio = 0.70; s.forest_ratio = 0.70; s.public_works_built = 3
	h.assert_eq("global hotel remains unbuilt before construction", "recovering", ResolverScript.resolve("global", s))
	s.hotel_active = true
	h.assert_eq("global flourishing at exact thresholds", "flourishing", ResolverScript.resolve("global", s))
	s.all_savings_nonneg = false
	h.assert_eq("global regresses when any savings turn negative", "recovering", ResolverScript.resolve("global", s))


func _case_farm(h) -> void:
	var s := _base(); s.soil_fertility = 24.99
	h.assert_eq("farm distressed below soil 25", "distressed", ResolverScript.resolve("farm", s))
	s = _base(); s.farm_savings = -0.01
	h.assert_eq("farm distressed in debt", "distressed", ResolverScript.resolve("farm", s))
	s = _base(); s.soil_fertility = 60.0; s.farm_expanded = true
	h.assert_eq("farm flourishing with expansion at soil 60", "flourishing", ResolverScript.resolve("farm", s))
	s.soil_fertility = 59.99
	h.assert_eq("farm regresses below flourishing soil", "recovering", ResolverScript.resolve("farm", s))


func _case_fishery(h) -> void:
	var s := _base(); s.fish_ratio = 0.2999
	h.assert_eq("fishery distressed below 30 percent", "distressed", ResolverScript.resolve("fishery", s))
	s = _base(); s.fish_ratio = 0.70; s.fishery_upgrade_levels = 2
	h.assert_eq("fishery flourishing with two levels at 70 percent", "flourishing", ResolverScript.resolve("fishery", s))
	s.fish_ratio = 0.69
	h.assert_eq("fishery regresses below 70 percent", "recovering", ResolverScript.resolve("fishery", s))
	s = _base(); s.fish_ratio = 0.70; s.fishery_hatchery = true
	h.assert_eq("fishery hatchery satisfies upgrade condition", "flourishing", ResolverScript.resolve("fishery", s))


func _case_forest(h) -> void:
	var s := _base(); s.forest_ratio = 0.2999
	h.assert_eq("forest distressed below 30 percent", "distressed", ResolverScript.resolve("forest", s))
	s = _base(); s.forest_ratio = 0.70; s.forest_upgrade_levels = 2
	h.assert_eq("forest flourishing with two levels at 70 percent", "flourishing", ResolverScript.resolve("forest", s))
	s.fire_last_season = true
	h.assert_eq("forest fire overrides flourishing state", "distressed", ResolverScript.resolve("forest", s))
	s = _base(); s.forest_ratio = 0.70; s.forest_lookout = true
	h.assert_eq("forest lookout satisfies upgrade condition", "flourishing", ResolverScript.resolve("forest", s))


func _case_mine(h) -> void:
	var s := _base(); s.mine_repair = 59.99
	h.assert_eq("mine distressed while closed below repair 60", "distressed", ResolverScript.resolve("mine", s))
	s = _base(); s.mine_open = true; s.mine_capacity = 80.0
	h.assert_eq("mine flourishing open at capacity 80", "flourishing", ResolverScript.resolve("mine", s))
	s.mine_scaled_back = true
	h.assert_eq("mine regresses when scaled back", "recovering", ResolverScript.resolve("mine", s))
	s.mine_shoestring = true
	h.assert_eq("mine shoestring is always distressed", "distressed", ResolverScript.resolve("mine", s))


func _case_town(h) -> void:
	var s := _base(); s.trust = 24.99
	h.assert_eq("town distressed below trust 25", "distressed", ResolverScript.resolve("town", s))
	s = _base(); s.trust = 60.0; s.public_works_built = 3
	h.assert_eq("town flourishing at exact thresholds", "flourishing", ResolverScript.resolve("town", s))
	s.public_works_built = 2
	h.assert_eq("town regresses below three public works", "recovering", ResolverScript.resolve("town", s))
	s.charter_revoked = true
	h.assert_eq("town charter revocation overrides recovery", "distressed", ResolverScript.resolve("town", s))


func _case_tourism(h) -> void:
	var s := _base(); s.hotel_construction = 59.99
	h.assert_eq("tourism distressed while closed below 60 percent", "distressed", ResolverScript.resolve("tourism", s))
	s = _base(); s.hotel_active = true; s.hotel_eco_resort = true
	h.assert_eq("tourism flourishing eco resort at quality 0.45", "flourishing", ResolverScript.resolve("tourism", s))
	s.env_quality = 0.4499
	h.assert_eq("tourism regresses below quality threshold", "recovering", ResolverScript.resolve("tourism", s))
	s = _base(); s.hotel_active = true; s.visitor_centre = true
	h.assert_eq("tourism visitor centre satisfies outcome condition", "flourishing", ResolverScript.resolve("tourism", s))
	s.hotel_budget_motel = true
	h.assert_eq("tourism budget motel overrides flourishing state", "distressed", ResolverScript.resolve("tourism", s))


func _case_hotel_phase(h) -> void:
	var s := _base(); s.hotel_construction = 0.0
	h.assert_eq("hotel site vacant before work", "vacant", ResolverScript.hotel_phase(s))
	s.hotel_construction = 0.01
	h.assert_eq("hotel frame appears after work begins", "building", ResolverScript.hotel_phase(s))
	s.hotel_active = true
	h.assert_eq("hotel completed after opening", "complete", ResolverScript.hotel_phase(s))


func _case_pure_and_unknown(h) -> void:
	var s := _base()
	var before: String = JSON.stringify(s)
	ResolverScript.resolve("global", s)
	h.assert_eq("resolver does not mutate input state", before, JSON.stringify(s))
	h.assert_eq("unknown context defaults to recovering", "recovering", ResolverScript.resolve("unknown", s))
