class_name SavingsModel
extends RefCounted

var farm_savings:    float = 0.0
var fishery_savings: float = 0.0
var forest_savings:  float = 0.0
var mine_savings:    float = 0.0
var hotel_savings:   float = 0.0

var farm_fert_level:    int = 0
var farm_rec_level:     int = 0
var fishery_hab_level:  int = 0
var fishery_enf_level:  int = 0
var fishery_gear_level: int = 0
var forest_fire_level:  int = 0
var forest_seed_level:  int = 0
var forest_eff_level:   int = 0
var mine_tech_level:    int = 0
var mine_auto_level:    int = 0
var mine_safety_level:  int = 0

var mine_expanded:       bool = false
var fishery_hatchery:    bool = false
var forest_lookout:      bool = false
var farm_expanded_1:     bool = false
var farm_expanded_2:     bool = false
var specialty_crop_unlocked:   bool = false
var premium_fishery_unlocked:  bool = false
var hardwood_program_unlocked: bool = false
var high_grade_ore_unlocked:   bool = false

const UPKEEP_PER_LEVEL: float = 2.0
const BASE_LEAK_RATE: float = 0.05
const AFFECTION_DISCOUNT_MAX: float = 0.20
# MVPv6: values are committee ids ("fishery"/"forest"/"mine") consumed by
# CommitteeCompositionModel.get_effective_affection in main.gd. Civic projects
# (handled in _set_pw_btn) use get_civic_effective_affection instead.
const UPGRADE_REP: Dictionary = {
	"fish_restock": "fishery", "fishery_hab": "fishery", "fishery_enf": "fishery",
	"fishery_gear": "fishery", "fishery_hatchery": "fishery", "premium_fishery": "fishery",
	"tree_replant": "forest", "forest_fire": "forest", "forest_seed": "forest",
	"forest_eff": "forest", "forest_lookout": "forest", "hardwood_program": "forest",
	"mine_permit": "mine", "mine_shore": "mine", "mine_tech": "mine",
	"mine_auto": "mine", "mine_safety": "mine", "mine_expand": "mine",
	"high_grade_ore": "mine",
}
const BASE_COSTS: Dictionary = {
	"soil_restore": 12.0, "farm_fert": 10.0, "farm_rec": 8.0,
	"fish_restock": 12.0, "fishery_hab": 8.0, "fishery_enf": 10.0,
	"tree_replant": 12.0, "forest_fire": 10.0, "forest_seed": 8.0,
	"mine_permit":  12.0, "mine_shore": 12.0, "mine_tech": 8.0, "mine_auto": 10.0,
	"fishery_gear": 12.0, "forest_eff": 10.0, "mine_safety": 12.0, "mine_expand": 45.0,
	"fishery_hatchery": 25.0, "forest_lookout": 20.0,
	"farm_expand_1": 45.0, "farm_expand_2": 60.0,
	"hotel_permit": 12.0,
	"specialty_crop": 25.0, "premium_fishery": 20.0,
	"hardwood_program": 20.0, "high_grade_ore": 25.0,
}

func get_farm_maintenance()    -> float: return (farm_fert_level    + farm_rec_level)    * UPKEEP_PER_LEVEL
func get_fishery_maintenance() -> float: return (fishery_hab_level  + fishery_enf_level  + fishery_gear_level) * UPKEEP_PER_LEVEL
func get_forest_maintenance()  -> float: return (forest_fire_level  + forest_seed_level  + forest_eff_level)   * UPKEEP_PER_LEVEL
func get_mine_maintenance()    -> float: return (mine_tech_level     + mine_auto_level    + mine_safety_level)  * UPKEEP_PER_LEVEL

func get_cost(base_cost: float, trust: float, affection: float = 0.0) -> float:
	var trust_mult: float = 1.0
	if trust >= 80.0: trust_mult = 0.70
	elif trust >= 65.0: trust_mult = 0.85
	var aff_mult: float = 1.0 - clampf(affection, 0.0, 100.0) / 100.0 * AFFECTION_DISCOUNT_MAX
	return base_cost * trust_mult * aff_mult

func _compute_leak(balance: float, affection: float) -> float:
	var aff := clampf(affection, 0.0, 100.0)
	var frac := BASE_LEAK_RATE * (1.0 - aff / 100.0)
	return maxf(0.0, balance) * frac

func update_year(farm_gross: float, fishery_gross: float, forest_gross: float, mine_gross: float, hotel_gross: float = 0.0, fishery_rep_aff: float = 0.0, forest_rep_aff: float = 0.0, mine_rep_aff: float = 0.0) -> Dictionary:
	var farm_net    := farm_gross    - get_farm_maintenance()
	var fishery_net := fishery_gross - get_fishery_maintenance()
	var forest_net  := forest_gross  - get_forest_maintenance()
	var mine_net    := mine_gross    - get_mine_maintenance()
	var hotel_net   := hotel_gross
	farm_savings    += farm_net
	fishery_savings += fishery_net
	forest_savings  += forest_net
	mine_savings    += mine_net
	hotel_savings   += hotel_net
	var fishery_leak := _compute_leak(fishery_savings, fishery_rep_aff)
	var forest_leak  := _compute_leak(forest_savings,  forest_rep_aff)
	var mine_leak    := _compute_leak(mine_savings,    mine_rep_aff)
	fishery_savings -= fishery_leak
	forest_savings  -= forest_leak
	mine_savings    -= mine_leak
	return {
		"farm_savings": farm_savings, "fishery_savings": fishery_savings,
		"forest_savings": forest_savings, "mine_savings": mine_savings,
		"hotel_savings": hotel_savings,
		"farm_net": farm_net, "fishery_net": fishery_net,
		"forest_net": forest_net, "mine_net": mine_net,
		"hotel_net": hotel_net,
		"farm_maintenance": get_farm_maintenance(),
		"fishery_maintenance": get_fishery_maintenance(),
		"forest_maintenance": get_forest_maintenance(),
		"mine_maintenance": get_mine_maintenance(),
		"fishery_leak": fishery_leak, "forest_leak": forest_leak, "mine_leak": mine_leak,
	}

func _deduct_waterfall(cost: float, primary: float, secondary: float) -> Array:
	if primary + secondary < cost: return [primary, secondary, false]
	var from_primary   := minf(primary, cost)
	var from_secondary := cost - from_primary
	return [primary - from_primary, secondary - from_secondary, true]

func can_afford(upgrade_name: String, trust: float, affection: float = 0.0) -> bool:
	var cost := get_cost(BASE_COSTS.get(upgrade_name, 0.0), trust, affection)
	match upgrade_name:
		"soil_restore", "farm_fert", "farm_rec", "farm_expand_1", "farm_expand_2", "specialty_crop":
			return farm_savings >= cost
		"fish_restock", "fishery_hab", "fishery_enf", "fishery_gear", "fishery_hatchery", "premium_fishery":
			return fishery_savings + farm_savings >= cost
		"tree_replant", "forest_fire", "forest_seed", "forest_eff", "forest_lookout", "hardwood_program":
			return forest_savings + farm_savings >= cost
		"mine_permit", "mine_shore", "mine_tech", "mine_auto", "mine_safety", "mine_expand", "high_grade_ore":
			return mine_savings + farm_savings >= cost
		"hotel_permit":
			return hotel_savings + farm_savings >= cost
	return false

func purchase(upgrade_name: String, trust: float, affection: float = 0.0) -> Dictionary:
	var cost   := get_cost(BASE_COSTS.get(upgrade_name, 0.0), trust, affection)
	var result := {"success": false, "cost": cost, "effect": 0.0}
	if not can_afford(upgrade_name, trust, affection): return result

	match upgrade_name:
		"soil_restore":
			farm_savings -= cost
			result["success"] = true; result["effect"] = 20.0
		"farm_fert":
			if farm_fert_level < 3:
				farm_savings -= cost
				farm_fert_level += 1; result["success"] = true
		"farm_rec":
			if farm_rec_level < 3:
				farm_savings -= cost
				farm_rec_level += 1; result["success"] = true
		"fish_restock":
			var r := _deduct_waterfall(cost, fishery_savings, farm_savings)
			fishery_savings = r[0]; farm_savings = r[1]
			result["success"] = true; result["effect"] = 25.0
		"fishery_hab":
			if fishery_hab_level < 3:
				var r := _deduct_waterfall(cost, fishery_savings, farm_savings)
				fishery_savings = r[0]; farm_savings = r[1]
				fishery_hab_level += 1; result["success"] = true
		"fishery_enf":
			if fishery_enf_level < 3:
				var r := _deduct_waterfall(cost, fishery_savings, farm_savings)
				fishery_savings = r[0]; farm_savings = r[1]
				fishery_enf_level += 1; result["success"] = true
		"tree_replant":
			var r := _deduct_waterfall(cost, forest_savings, farm_savings)
			forest_savings = r[0]; farm_savings = r[1]
			result["success"] = true; result["effect"] = 100.0
		"forest_fire":
			if forest_fire_level < 3:
				var r := _deduct_waterfall(cost, forest_savings, farm_savings)
				forest_savings = r[0]; farm_savings = r[1]
				forest_fire_level += 1; result["success"] = true
		"forest_seed":
			if forest_seed_level < 3:
				var r := _deduct_waterfall(cost, forest_savings, farm_savings)
				forest_savings = r[0]; farm_savings = r[1]
				forest_seed_level += 1; result["success"] = true
		"mine_permit":
			var r := _deduct_waterfall(cost, mine_savings, farm_savings)
			mine_savings = r[0]; farm_savings = r[1]
			result["success"] = true; result["effect"] = 6.0
		"mine_shore":
			var r := _deduct_waterfall(cost, mine_savings, farm_savings)
			mine_savings = r[0]; farm_savings = r[1]
			result["success"] = true; result["effect"] = 20.0
		"mine_tech":
			if mine_tech_level < 3:
				var r := _deduct_waterfall(cost, mine_savings, farm_savings)
				mine_savings = r[0]; farm_savings = r[1]
				mine_tech_level += 1; result["success"] = true
		"mine_auto":
			if mine_auto_level < 3:
				var r := _deduct_waterfall(cost, mine_savings, farm_savings)
				mine_savings = r[0]; farm_savings = r[1]
				mine_auto_level += 1; result["success"] = true
		"fishery_gear":
			if fishery_gear_level < 3:
				var r := _deduct_waterfall(cost, fishery_savings, farm_savings)
				fishery_savings = r[0]; farm_savings = r[1]
				fishery_gear_level += 1; result["success"] = true
		"forest_eff":
			if forest_eff_level < 3:
				var r := _deduct_waterfall(cost, forest_savings, farm_savings)
				forest_savings = r[0]; farm_savings = r[1]
				forest_eff_level += 1; result["success"] = true
		"mine_safety":
			if mine_safety_level < 3:
				var r := _deduct_waterfall(cost, mine_savings, farm_savings)
				mine_savings = r[0]; farm_savings = r[1]
				mine_safety_level += 1; result["success"] = true
		"mine_expand":
			if not mine_expanded:
				var r := _deduct_waterfall(cost, mine_savings, farm_savings)
				mine_savings = r[0]; farm_savings = r[1]
				mine_expanded = true; result["success"] = true
		"hotel_permit":
			var r := _deduct_waterfall(cost, hotel_savings, farm_savings)
			hotel_savings = r[0]; farm_savings = r[1]
			result["success"] = true; result["effect"] = 10.0
		"fishery_hatchery":
			if not fishery_hatchery:
				var r := _deduct_waterfall(cost, fishery_savings, farm_savings)
				fishery_savings = r[0]; farm_savings = r[1]
				fishery_hatchery = true; result["success"] = true
		"forest_lookout":
			if not forest_lookout:
				var r := _deduct_waterfall(cost, forest_savings, farm_savings)
				forest_savings = r[0]; farm_savings = r[1]
				forest_lookout = true; result["success"] = true
		"farm_expand_1":
			if not farm_expanded_1:
				farm_savings -= cost
				farm_expanded_1 = true; result["success"] = true
		"farm_expand_2":
			if not farm_expanded_2 and farm_expanded_1:
				farm_savings -= cost
				farm_expanded_2 = true; result["success"] = true
		"specialty_crop":
			if not specialty_crop_unlocked:
				farm_savings -= cost
				specialty_crop_unlocked = true; result["success"] = true
		"premium_fishery":
			if not premium_fishery_unlocked:
				var r := _deduct_waterfall(cost, fishery_savings, farm_savings)
				fishery_savings = r[0]; farm_savings = r[1]
				premium_fishery_unlocked = true; result["success"] = true
		"hardwood_program":
			if not hardwood_program_unlocked:
				var r := _deduct_waterfall(cost, forest_savings, farm_savings)
				forest_savings = r[0]; farm_savings = r[1]
				hardwood_program_unlocked = true; result["success"] = true
		"high_grade_ore":
			if not high_grade_ore_unlocked:
				var r := _deduct_waterfall(cost, mine_savings, farm_savings)
				mine_savings = r[0]; farm_savings = r[1]
				high_grade_ore_unlocked = true; result["success"] = true
	return result

func serialize() -> Dictionary:
	return {
		"farm_savings": farm_savings, "fishery_savings": fishery_savings,
		"forest_savings": forest_savings, "mine_savings": mine_savings, "hotel_savings": hotel_savings,
		"farm_fert_level": farm_fert_level, "farm_rec_level": farm_rec_level,
		"fishery_hab_level": fishery_hab_level, "fishery_enf_level": fishery_enf_level,
		"fishery_gear_level": fishery_gear_level, "forest_fire_level": forest_fire_level,
		"forest_seed_level": forest_seed_level, "forest_eff_level": forest_eff_level,
		"mine_tech_level": mine_tech_level, "mine_auto_level": mine_auto_level,
		"mine_safety_level": mine_safety_level,
		"mine_expanded": mine_expanded, "fishery_hatchery": fishery_hatchery,
		"forest_lookout": forest_lookout, "farm_expanded_1": farm_expanded_1,
		"farm_expanded_2": farm_expanded_2, "specialty_crop_unlocked": specialty_crop_unlocked,
		"premium_fishery_unlocked": premium_fishery_unlocked,
		"hardwood_program_unlocked": hardwood_program_unlocked,
		"high_grade_ore_unlocked": high_grade_ore_unlocked,
	}

func deserialize(data: Dictionary) -> void:
	farm_savings = float(data.get("farm_savings", farm_savings))
	fishery_savings = float(data.get("fishery_savings", fishery_savings))
	forest_savings = float(data.get("forest_savings", forest_savings))
	mine_savings = float(data.get("mine_savings", mine_savings))
	hotel_savings = float(data.get("hotel_savings", hotel_savings))
	farm_fert_level = int(data.get("farm_fert_level", farm_fert_level))
	farm_rec_level = int(data.get("farm_rec_level", farm_rec_level))
	fishery_hab_level = int(data.get("fishery_hab_level", fishery_hab_level))
	fishery_enf_level = int(data.get("fishery_enf_level", fishery_enf_level))
	fishery_gear_level = int(data.get("fishery_gear_level", fishery_gear_level))
	forest_fire_level = int(data.get("forest_fire_level", forest_fire_level))
	forest_seed_level = int(data.get("forest_seed_level", forest_seed_level))
	forest_eff_level = int(data.get("forest_eff_level", forest_eff_level))
	mine_tech_level = int(data.get("mine_tech_level", mine_tech_level))
	mine_auto_level = int(data.get("mine_auto_level", mine_auto_level))
	mine_safety_level = int(data.get("mine_safety_level", mine_safety_level))
	mine_expanded = bool(data.get("mine_expanded", mine_expanded))
	fishery_hatchery = bool(data.get("fishery_hatchery", fishery_hatchery))
	forest_lookout = bool(data.get("forest_lookout", forest_lookout))
	farm_expanded_1 = bool(data.get("farm_expanded_1", farm_expanded_1))
	farm_expanded_2 = bool(data.get("farm_expanded_2", farm_expanded_2))
	specialty_crop_unlocked = bool(data.get("specialty_crop_unlocked", specialty_crop_unlocked))
	premium_fishery_unlocked = bool(data.get("premium_fishery_unlocked", premium_fishery_unlocked))
	hardwood_program_unlocked = bool(data.get("hardwood_program_unlocked", hardwood_program_unlocked))
	high_grade_ore_unlocked = bool(data.get("high_grade_ore_unlocked", high_grade_ore_unlocked))
