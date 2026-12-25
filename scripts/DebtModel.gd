class_name DebtModel
extends RefCounted

const INTEREST_RATE: float = 0.15

func apply_debt(farm_s: float, fishery_s: float, forest_s: float,
		mine_s: float, town_s: float) -> Dictionary:
	var trust_delta: float = 0.0
	var fish_sat_delta: float = 0.0
	var forest_sat_delta: float = 0.0
	var mine_sat_delta: float = 0.0

	var farm_interest    := farm_s    * INTEREST_RATE if farm_s    < 0.0 else 0.0
	var fishery_interest := fishery_s * INTEREST_RATE if fishery_s < 0.0 else 0.0
	var forest_interest  := forest_s  * INTEREST_RATE if forest_s  < 0.0 else 0.0
	var mine_interest    := mine_s    * INTEREST_RATE if mine_s    < 0.0 else 0.0
	var town_interest    := town_s    * INTEREST_RATE if town_s    < 0.0 else 0.0

	if farm_s    < 0.0: trust_delta -= 1.0
	if fishery_s < 0.0: trust_delta -= 1.0; fish_sat_delta   -= 2.0
	if forest_s  < 0.0: trust_delta -= 1.0; forest_sat_delta -= 2.0
	if mine_s    < 0.0: trust_delta -= 1.0; mine_sat_delta   -= 2.0
	if town_s    < 0.0: trust_delta -= 1.0

	return {
		"farm_interest": farm_interest, "fishery_interest": fishery_interest,
		"forest_interest": forest_interest, "mine_interest": mine_interest,
		"town_interest": town_interest,
		"trust_delta": trust_delta, "fish_sat_delta": fish_sat_delta,
		"forest_sat_delta": forest_sat_delta, "mine_sat_delta": mine_sat_delta,
	}
