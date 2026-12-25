class_name SurplusAllocationModel
extends RefCounted

var reserve_fund: float = 5.0  # carry-in from previous winter (Y1S1 cold-start grant)

func allocate_surplus(
		enforcement_budget: float, maintenance_budget: float, legal_budget: float,
		surplus: float,
		player_enforcement_share: float, player_maintenance_share: float,
		player_legal_share: float, player_reserve_share: float) -> Dictionary:

	if surplus <= 0.0:
		return {
			"enforcement_budget": enforcement_budget,
			"maintenance_budget": maintenance_budget,
			"legal_budget":       legal_budget,
			"reserve_fund":       reserve_fund,
		}

	var total_share := player_enforcement_share + player_maintenance_share \
			+ player_legal_share + player_reserve_share

	if total_share <= 0.0:
		player_enforcement_share = 0.0
		player_maintenance_share = 0.0
		player_legal_share       = 0.0
		player_reserve_share     = 1.0
		total_share = 1.0

	enforcement_budget += surplus * (player_enforcement_share / total_share)
	maintenance_budget += surplus * (player_maintenance_share / total_share)
	legal_budget       += surplus * (player_legal_share       / total_share)
	reserve_fund       += surplus * (player_reserve_share     / total_share)

	return {
		"enforcement_budget": enforcement_budget,
		"maintenance_budget": maintenance_budget,
		"legal_budget":       legal_budget,
		"reserve_fund":       reserve_fund,
	}

func serialize() -> Dictionary:
	return {"reserve_fund": reserve_fund}

func deserialize(data: Dictionary) -> void:
	reserve_fund = float(data.get("reserve_fund", reserve_fund))
