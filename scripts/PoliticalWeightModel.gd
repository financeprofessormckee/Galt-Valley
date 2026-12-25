class_name PoliticalWeightModel
extends RefCounted

const MIN_CAPTURE            := 0.6
const MAX_CAPTURE            := 0.95
const MIN_WEIGHT             := 0.10
const DISSATISFACTION_STRENGTH := 0.5

func compute_allocations(
		fish_income: float, forest_income: float, mine_income: float, farm_income: float,
		fish_sat: float, forest_sat: float, mine_sat: float,
		tax_revenue: float, trust: float) -> Dictionary:

	# Step 1: Trust-based capture ratio (preserved from v2)
	var t := trust / 100.0
	var capture_ratio := MAX_CAPTURE - (MAX_CAPTURE - MIN_CAPTURE) * t
	var committee_pool := tax_revenue * capture_ratio
	var trust_surplus  := tax_revenue - committee_pool

	# Step 2: Tax shares from lagged sector incomes
	var total_income := fish_income + forest_income + mine_income + farm_income
	var fish_share: float; var forest_share: float
	var mine_share: float; var farm_share: float
	if total_income > 0.0:
		fish_share   = fish_income   / total_income
		forest_share = forest_income / total_income
		mine_share   = mine_income   / total_income
		farm_share   = farm_income   / total_income
	else:
		fish_share = 0.25; forest_share = 0.25; mine_share = 0.25; farm_share = 0.25

	# Step 3: Diminishing returns via sqrt
	var fish_power   := sqrt(fish_share)
	var forest_power := sqrt(forest_share)
	var mine_power   := sqrt(mine_share)
	var farm_power   := sqrt(farm_share)

	# Step 4: Satisfaction multiplier (committees only; farm is private, no modifier)
	var fish_raw   := fish_power   * (1.0 + DISSATISFACTION_STRENGTH * (1.0 - fish_sat   / 100.0))
	var forest_raw := forest_power * (1.0 + DISSATISFACTION_STRENGTH * (1.0 - forest_sat / 100.0))
	var mine_raw   := mine_power   * (1.0 + DISSATISFACTION_STRENGTH * (1.0 - mine_sat   / 100.0))
	var farm_raw   := farm_power

	# Step 5: Normalize
	var total_raw := fish_raw + forest_raw + mine_raw + farm_raw
	var weights   := [fish_raw / total_raw, forest_raw / total_raw,
					  mine_raw / total_raw, farm_raw   / total_raw]

	# Step 6: Minimum influence floor
	weights = _apply_min_floor(weights)

	# Step 7: Allocate; farm's share folds into surplus
	return {
		"enforcement_budget": committee_pool * weights[0],
		"maintenance_budget": committee_pool * weights[1],
		"legal_budget":       committee_pool * weights[2],
		"surplus":            trust_surplus  + committee_pool * weights[3],
	}

func _apply_min_floor(weights: Array) -> Array:
	var result      := weights.duplicate()
	var deficit     := 0.0
	var above_idx   := []
	var above_total := 0.0
	for i in range(4):
		if weights[i] < MIN_WEIGHT:
			deficit    += MIN_WEIGHT - weights[i]
			result[i]   = MIN_WEIGHT
		else:
			above_idx.append(i)
			above_total += weights[i]
	if deficit > 0.0 and above_total > 0.0:
		for i in above_idx:
			result[i] -= deficit * (weights[i] / above_total)
	return result
