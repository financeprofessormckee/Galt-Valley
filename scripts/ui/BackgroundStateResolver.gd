class_name BackgroundStateResolver
extends RefCounted

const DISTRESSED: String = "distressed"
const RECOVERING: String = "recovering"
const FLOURISHING: String = "flourishing"
const CONTEXTS: Array = ["global", "farm", "fishery", "forest", "mine", "town", "tourism"]


static func resolve(context_id: String, state: Dictionary) -> String:
	match context_id:
		"global": return _global_tier(state)
		"farm": return _farm_tier(state)
		"fishery": return _fishery_tier(state)
		"forest": return _forest_tier(state)
		"mine": return _mine_tier(state)
		"town": return _town_tier(state)
		"tourism": return _tourism_tier(state)
		_: return RECOVERING


static func hotel_phase(state: Dictionary) -> String:
	if bool(state.get("hotel_active", false)):
		return "complete"
	if float(state.get("hotel_construction", 0.0)) > 0.0:
		return "building"
	return "vacant"


static func _global_tier(s: Dictionary) -> String:
	if bool(s.get("charter_revoked", false)) or float(s.get("trust", 0.0)) < 25.0 \
			or float(s.get("fish_ratio", 0.0)) < 0.30 or float(s.get("forest_ratio", 0.0)) < 0.30:
		return DISTRESSED
	if bool(s.get("hotel_active", false)) and float(s.get("trust", 0.0)) >= 60.0 \
			and float(s.get("fish_ratio", 0.0)) >= 0.70 \
			and float(s.get("forest_ratio", 0.0)) >= 0.70 and bool(s.get("all_savings_nonneg", false)) \
			and int(s.get("public_works_built", 0)) >= 3:
		return FLOURISHING
	return RECOVERING


static func _farm_tier(s: Dictionary) -> String:
	if float(s.get("soil_fertility", 0.0)) < 25.0 or float(s.get("farm_savings", 0.0)) < 0.0:
		return DISTRESSED
	if float(s.get("soil_fertility", 0.0)) >= 60.0 and (bool(s.get("farm_expanded", false)) \
			or bool(s.get("specialty_crop", false))):
		return FLOURISHING
	return RECOVERING


static func _fishery_tier(s: Dictionary) -> String:
	if float(s.get("fish_ratio", 0.0)) < 0.30:
		return DISTRESSED
	if float(s.get("fish_ratio", 0.0)) >= 0.70 and (int(s.get("fishery_upgrade_levels", 0)) >= 2 \
			or bool(s.get("fishery_hatchery", false))):
		return FLOURISHING
	return RECOVERING


static func _forest_tier(s: Dictionary) -> String:
	if float(s.get("forest_ratio", 0.0)) < 0.30 or bool(s.get("fire_last_season", false)):
		return DISTRESSED
	if float(s.get("forest_ratio", 0.0)) >= 0.70 and (int(s.get("forest_upgrade_levels", 0)) >= 2 \
			or bool(s.get("forest_lookout", false))):
		return FLOURISHING
	return RECOVERING


static func _mine_tier(s: Dictionary) -> String:
	if bool(s.get("mine_shoestring", false)):
		return DISTRESSED
	if not bool(s.get("mine_open", false)) and float(s.get("mine_repair", 0.0)) < 60.0:
		return DISTRESSED
	if bool(s.get("mine_open", false)) and float(s.get("mine_capacity", 0.0)) >= 80.0 \
			and not bool(s.get("mine_scaled_back", false)):
		return FLOURISHING
	return RECOVERING


static func _town_tier(s: Dictionary) -> String:
	if bool(s.get("charter_revoked", false)) or float(s.get("trust", 0.0)) < 25.0:
		return DISTRESSED
	if float(s.get("trust", 0.0)) >= 60.0 and bool(s.get("all_savings_nonneg", false)) \
			and int(s.get("public_works_built", 0)) >= 3:
		return FLOURISHING
	return RECOVERING


static func _tourism_tier(s: Dictionary) -> String:
	if bool(s.get("hotel_budget_motel", false)):
		return DISTRESSED
	if not bool(s.get("hotel_active", false)) and float(s.get("hotel_construction", 0.0)) < 60.0:
		return DISTRESSED
	if bool(s.get("hotel_active", false)) and float(s.get("env_quality", 0.0)) >= 0.45 \
			and (bool(s.get("hotel_eco_resort", false)) or bool(s.get("visitor_centre", false))):
		return FLOURISHING
	return RECOVERING
