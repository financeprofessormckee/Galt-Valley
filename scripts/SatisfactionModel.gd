class_name SatisfactionModel
extends RefCounted

var fish_satisfaction: float = 0.0
var forest_satisfaction: float = 0.0
var mine_satisfaction: float = 0.0

var fish_last_income: float = 0.0
var forest_last_income: float = 0.0
var mine_last_income: float = 0.0
var mine_last_repair: float = 0.0

const LOW_THRESHOLD := 0.4
const CRITICAL_THRESHOLD := 0.2
const LOW_TRUST_THRESHOLD := 40.0
const HIGH_TRUST_THRESHOLD := 60.0

func update_year(
		fish_income: float, forest_income: float, mine_income: float,
		tax_rate: float,
		fish_collapsed: bool, fire_triggered: bool,
		fish_stock: float, fish_capacity: float,
		forest_stock: float, forest_capacity: float,
		mine_open: bool, mine_capacity: float, repair_progress: float, trust: float,
		community_hall_bonus: bool = false) -> Dictionary:
	var hall: float = 3.0 if community_hall_bonus else 0.0
	var fish_bd   = _update_fishery(fish_income, tax_rate, fish_collapsed, fish_stock, fish_capacity, trust, hall)
	var forest_bd = _update_forest(forest_income, tax_rate, fire_triggered, forest_stock, forest_capacity, trust, hall)
	var mine_bd   = _update_mine(mine_income, tax_rate, mine_open, mine_capacity, repair_progress, trust, hall)
	return {
		"fish_satisfaction": fish_satisfaction,
		"forest_satisfaction": forest_satisfaction,
		"mine_satisfaction": mine_satisfaction,
		"fish_bd": fish_bd,
		"forest_bd": forest_bd,
		"mine_bd": mine_bd,
	}

func _update_fishery(income: float, tax_rate: float, collapsed: bool, stock: float, capacity: float, trust: float, hall: float) -> Dictionary:
	var after_tax := income * (1.0 - tax_rate)
	var income_component := (after_tax - fish_last_income) * 0.05
	var shock_component := -6.0 if collapsed else 0.0
	var sustainability_component := 0.0
	if stock < LOW_THRESHOLD * capacity:
		sustainability_component -= 2.0
	if stock < CRITICAL_THRESHOLD * capacity:
		sustainability_component -= 3.0
	var trust_component := 1.0 if trust > HIGH_TRUST_THRESHOLD else (-1.0 if trust < LOW_TRUST_THRESHOLD else 0.0)
	var mean_reversion := (50.0 - fish_satisfaction) * 0.03
	var delta := clampf(income_component + shock_component + sustainability_component + trust_component + mean_reversion + hall, -8.0, 8.0)
	fish_satisfaction = clampf(fish_satisfaction + delta, 0.0, 100.0)
	fish_last_income = after_tax
	return {"delta": delta, "income": income_component, "shock": shock_component, "sustain": sustainability_component, "trust": trust_component, "reversion": mean_reversion, "hall": hall}

func _update_forest(income: float, tax_rate: float, fire: bool, stock: float, capacity: float, trust: float, hall: float) -> Dictionary:
	var after_tax := income * (1.0 - tax_rate)
	var income_component := (after_tax - forest_last_income) * 0.05
	var shock_component := -5.0 if fire else 0.0
	var sustainability_component := 0.0
	if stock < LOW_THRESHOLD * capacity:
		sustainability_component -= 1.0
	if stock < CRITICAL_THRESHOLD * capacity:
		sustainability_component -= 2.0
	var trust_component := 1.0 if trust > HIGH_TRUST_THRESHOLD else (-1.0 if trust < LOW_TRUST_THRESHOLD else 0.0)
	var mean_reversion := (50.0 - forest_satisfaction) * 0.03
	var delta := clampf(income_component + shock_component + sustainability_component + trust_component + mean_reversion + hall, -8.0, 8.0)
	forest_satisfaction = clampf(forest_satisfaction + delta, 0.0, 100.0)
	forest_last_income = after_tax
	return {"delta": delta, "income": income_component, "shock": shock_component, "sustain": sustainability_component, "trust": trust_component, "reversion": mean_reversion, "hall": hall}

func _update_mine(income: float, tax_rate: float, mine_open: bool, mine_capacity: float, repair_progress: float, trust: float, hall: float) -> Dictionary:
	var mean_reversion := (50.0 - mine_satisfaction) * 0.03
	var delta: float
	var bd: Dictionary
	if not mine_open:
		var progress_delta := repair_progress - mine_last_repair
		mine_last_repair = repair_progress
		var income_component := progress_delta * 0.1
		var shock_component := -2.0 if progress_delta <= 0.0 else 0.0
		delta = clampf(income_component + shock_component + mean_reversion + hall, -8.0, 8.0)
		bd = {"delta": delta, "income": income_component, "shock": shock_component, "sustain": 0.0, "trust": 0.0, "reversion": mean_reversion, "hall": hall}
	else:
		var after_tax := income * (1.0 - tax_rate)
		var income_component := (after_tax - mine_last_income) * 0.05
		var sustainability_component := 1.0 if trust > HIGH_TRUST_THRESHOLD else (-1.0 if trust < LOW_TRUST_THRESHOLD else 0.0)
		var capacity_component := -1.0 if mine_capacity < 70.0 else 0.0
		delta = clampf(income_component + sustainability_component + capacity_component + mean_reversion + hall, -8.0, 8.0)
		mine_last_income = after_tax
		bd = {"delta": delta, "income": income_component, "shock": capacity_component, "sustain": 0.0, "trust": sustainability_component, "reversion": mean_reversion, "hall": hall}
	mine_satisfaction = clampf(mine_satisfaction + delta, 0.0, 100.0)
	return bd

func serialize() -> Dictionary:
	return {
		"fish_satisfaction": fish_satisfaction, "forest_satisfaction": forest_satisfaction,
		"mine_satisfaction": mine_satisfaction, "fish_last_income": fish_last_income,
		"forest_last_income": forest_last_income, "mine_last_income": mine_last_income,
		"mine_last_repair": mine_last_repair,
	}

func deserialize(data: Dictionary) -> void:
	fish_satisfaction = float(data.get("fish_satisfaction", fish_satisfaction))
	forest_satisfaction = float(data.get("forest_satisfaction", forest_satisfaction))
	mine_satisfaction = float(data.get("mine_satisfaction", mine_satisfaction))
	fish_last_income = float(data.get("fish_last_income", fish_last_income))
	forest_last_income = float(data.get("forest_last_income", forest_last_income))
	mine_last_income = float(data.get("mine_last_income", mine_last_income))
	mine_last_repair = float(data.get("mine_last_repair", mine_last_repair))
