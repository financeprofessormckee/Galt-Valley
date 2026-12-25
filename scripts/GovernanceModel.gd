class_name GovernanceModel
extends RefCounted

const COLLAPSE_THRESHOLD := 200.0
const SUSTAINABLE_FOREST_STOCK := 500.0
const A := 0.5
const B := 0.3
const C := 0.4
const D := 0.2
const AGGRESSIVE_INVESTMENT := 40.0
const MAINTENANCE_MINIMUM := 5.0

func compute_allocations(state: Dictionary) -> Dictionary:
	return {
		"enforcement_demand": _desired_enforcement(state),
		"maintenance_demand": _desired_maintenance(state),
		"legal_demand": _desired_legal(state),
	}

func _desired_enforcement(state: Dictionary) -> float:
	var collapse_risk := maxf(0.0, COLLAPSE_THRESHOLD - state["fish_stock"])
	var illegal_pressure: float = state["illegal_harvest"]
	return 10.0 + A * collapse_risk + B * illegal_pressure

func _desired_maintenance(state: Dictionary) -> float:
	var fire_signal := 1.0 if state["recent_fire_damage"] else 0.0
	var low_stock_signal := maxf(0.0, SUSTAINABLE_FOREST_STOCK - state["forest_stock"])
	return 10.0 + C * fire_signal + D * low_stock_signal

func _desired_legal(state: Dictionary) -> float:
	if not state["mine_open"]:
		return AGGRESSIVE_INVESTMENT
	return MAINTENANCE_MINIMUM
