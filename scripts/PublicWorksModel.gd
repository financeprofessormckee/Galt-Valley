class_name PublicWorksModel
extends RefCounted

var is_built: Dictionary = {
	"nature_trails": false,
	"town_square": false,
	"municipal_records": false,
	"upgraded_roads": false,
	"visitor_centre": false,
	"community_hall": false
}

const COSTS: Dictionary = {
	"nature_trails": 15.0,
	"town_square": 25.0,
	"municipal_records": 40.0,
	"upgraded_roads": 60.0,
	"visitor_centre": 35.0,
	"community_hall": 30.0
}

const UPKEEP: Dictionary = {
	"nature_trails": 1.0,
	"town_square": 2.0,
	"municipal_records": 4.0,
	"upgraded_roads": 7.5,
	"visitor_centre": 0.0,
	"community_hall": 0.0
}

const AFFECTION_DISCOUNT_MAX: float = 0.20

func get_discounted_cost(project: String, trust: float, mayor_affection: float = 0.0) -> float:
	var base: float = COSTS[project]
	var trust_mult: float = 1.0
	if trust >= 80.0:
		trust_mult = 0.70
	elif trust >= 65.0:
		trust_mult = 0.85
	var aff_mult: float = 1.0 - clampf(mayor_affection, 0.0, 100.0) / 100.0 * AFFECTION_DISCOUNT_MAX
	return base * trust_mult * aff_mult

func purchase(project: String, town_savings: float, farm_savings: float, trust: float, mayor_affection: float = 0.0) -> Dictionary:
	if is_built[project]:
		return {"success": false, "town_deduction": 0.0, "farm_deduction": 0.0}
	var cost: float = get_discounted_cost(project, trust, mayor_affection)
	if town_savings + farm_savings < cost:
		return {"success": false, "town_deduction": 0.0, "farm_deduction": 0.0}
	var town_ded: float = min(town_savings, cost)
	var farm_ded: float = cost - town_ded
	is_built[project] = true
	return {"success": true, "town_deduction": town_ded, "farm_deduction": farm_ded}

func get_required_maintenance() -> float:
	var total: float = 0.0
	for p in is_built:
		if is_built[p]:
			total += UPKEEP[p]
	return total

func get_effects(allocated_maintenance: float, nature_health: float) -> Dictionary:
	var required: float = get_required_maintenance()
	var fully_funded: bool = required > 0.0 and allocated_maintenance >= required

	var trails_trust: float = 0.0
	if is_built["nature_trails"]:
		trails_trust = 5.0 * nature_health if fully_funded else 0.0

	var square_trust: float = 0.0
	if is_built["town_square"]:
		square_trust = 10.0 if fully_funded else -5.0

	var budget_efficiency: float = 1.20 if (is_built["municipal_records"] and fully_funded) else 1.0
	var income_multiplier: float = 1.10 if (is_built["upgraded_roads"] and fully_funded) else 1.0

	return {
		"trust_bonus": trails_trust + square_trust,
		"budget_efficiency": budget_efficiency,
		"income_multiplier": income_multiplier,
		"required_maintenance": required,
		"is_fully_funded": fully_funded,
		"visitor_centre_active": is_built["visitor_centre"],
		"community_hall_active": is_built["community_hall"]
	}

func serialize() -> Dictionary:
	return {"is_built": is_built.duplicate(true)}

func deserialize(data: Dictionary) -> void:
	var saved: Dictionary = data.get("is_built", {})
	for key in is_built.keys():
		is_built[key] = bool(saved.get(key, is_built[key]))
