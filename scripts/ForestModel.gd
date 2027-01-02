class_name ForestModel
extends RefCounted

var tree_stock: float = 50.0
var carrying_capacity: float = 1000.0
var growth_rate: float = 0.2
var fire_threshold: float = 0.3
var fire_damage_fraction: float = 0.5
var maintenance_half_sat: float = 50.0
var min_half_sat: float = 5.0
var wood_price: float = 1.0
var reseeding_rate: float = 5.0
var prev_income: float = 0.0
var prev_prev_income: float = 0.0
var hardwood_unlocked: bool = false
var last_logging_intensity: float = 0.0
var last_premium_share: float = 0.0

const BASE_INTENSITY := 0.30
const ALPHA_INCOME   := 0.40
const BETA_DISSAT    := 0.40
const GAMMA_TRUST    := 0.30
const MAX_INTENSITY  := 0.90
const MIN_INTENSITY  := 0.00

const BASE_PREM      := 0.10
const ALPHA_PREM     := 0.45
const BETA_PREM      := 0.30
const GAMMA_PREM     := 0.45
const MAX_PREM       := 0.80
const PREMIUM_PRICE_MULT   := 2.5
const PREMIUM_GROWTH_DRAG  := 0.60
const PREMIUM_FIRE_DAMAGE  := 0.25  # added to fire_damage_fraction at premium=1
const PREMIUM_STOCK_HIGH   := 400.0
const PREMIUM_STOCK_LOW    := 200.0

const PLAYER_EXTRACT_AMOUNT: float = 5.0
const PLAYER_EXTRACT_PRICE:  float = 12.0

func apply_player_extract() -> Dictionary:
	var amount: float = minf(PLAYER_EXTRACT_AMOUNT, tree_stock)
	tree_stock -= amount
	var income: float = (amount / PLAYER_EXTRACT_AMOUNT) * PLAYER_EXTRACT_PRICE * wood_price
	return {"stock_delta": amount, "income": income}

func update_year(forest_satisfaction: float, trust: float, institutional_multiplier: float, seed_level: int = 0, income_multiplier: float = 1.0, eff_level: int = 0, premium_event_mult: float = 1.0, committee_profile: Dictionary = {}) -> Dictionary:
	var stock_at_start: float = tree_stock
	var income_delta_norm := 0.0
	if prev_prev_income > 0.0:
		income_delta_norm = (prev_income - prev_prev_income) / prev_prev_income
	var income_pressure   := maxf(0.0, -income_delta_norm)
	var dissat_pressure   := (100.0 - forest_satisfaction) / 100.0
	var trust_restraint   := trust / 100.0
	var worker_pressure   := dissat_pressure  # MVPv6 proxy; separate worker sat tbd
	var base_int := BASE_INTENSITY + ALPHA_INCOME * income_pressure + BETA_DISSAT * dissat_pressure - GAMMA_TRUST * trust_restraint
	var resource_stress := clampf((0.70 - tree_stock / carrying_capacity) / 0.70, 0.0, 1.0)
	var ext_bias    := float(committee_profile.get("extraction_bias_pp", 0.0)) / 100.0
	var stress_res  := resource_stress * float(committee_profile.get("resource_stress_restraint_pp", 0.0)) / 100.0
	var income_resp := income_pressure * float(committee_profile.get("income_pressure_response_pp", 0.0)) / 100.0
	var worker_resp := worker_pressure * float(committee_profile.get("worker_pressure_response_pp", 0.0)) / 100.0
	var trust_resp  := trust_restraint * float(committee_profile.get("trust_restraint_pp", 0.0)) / 100.0
	var logging_intensity := clampf(base_int + ext_bias - stress_res + income_resp + worker_resp - trust_resp, MIN_INTENSITY, MAX_INTENSITY)
	var premium_share: float = 0.0
	if hardwood_unlocked:
		premium_share = clampf(
			BASE_PREM + ALPHA_PREM * income_pressure + BETA_PREM * dissat_pressure - GAMMA_PREM * trust_restraint,
			0.0, MAX_PREM
		)
	last_logging_intensity = logging_intensity
	last_premium_share = premium_share

	var effective_reseeding_rate: float = 5.0 + 10.0 * seed_level
	var effective_growth_rate: float = growth_rate * (1.0 - PREMIUM_GROWTH_DRAG * premium_share)
	var growth: float = effective_growth_rate * tree_stock * (1.0 - tree_stock / carrying_capacity) + effective_reseeding_rate
	var harvest: float = tree_stock * logging_intensity
	tree_stock = clampf(tree_stock + growth - harvest, 0.0, carrying_capacity)

	var eff_multiplier: float = 1.0 + 0.05 * eff_level
	var premium_price_mult: float = 1.0
	if stock_at_start >= PREMIUM_STOCK_HIGH:
		premium_price_mult = PREMIUM_PRICE_MULT
	elif stock_at_start > PREMIUM_STOCK_LOW:
		premium_price_mult = 1.0 + (stock_at_start - PREMIUM_STOCK_LOW) / (PREMIUM_STOCK_HIGH - PREMIUM_STOCK_LOW) * (PREMIUM_PRICE_MULT - 1.0)
	var staple_harvest:  float = harvest * (1.0 - premium_share)
	var premium_harvest: float = harvest * premium_share
	var staple_income:   float = staple_harvest  * wood_price * income_multiplier * eff_multiplier
	var premium_income:  float = premium_harvest * wood_price * premium_price_mult * income_multiplier * eff_multiplier * premium_event_mult
	var income: float = staple_income + premium_income
	prev_prev_income = prev_income
	prev_income = income

	return {
		"tree_stock": tree_stock,
		"harvest": harvest,
		"fire_event": false,
		"income": income,
		"staple_income": staple_income,
		"premium_income": premium_income,
		"premium_share": premium_share,
		"logging_intensity": logging_intensity,
		"breakdown": {"base": base_int, "extraction_bias": ext_bias, "stress_restraint": stress_res, "income_response": income_resp, "worker_response": worker_resp, "trust_restraint": trust_resp, "final": logging_intensity},
	}

func roll_fire(maintenance_budget: float, institutional_multiplier: float, fire_level: int = 0, extra_fire_pressure: float = 0.0) -> Dictionary:
	var effective_half_sat: float = min_half_sat + last_logging_intensity * (maintenance_half_sat - min_half_sat)
	var effective_maintenance: float = maintenance_budget * institutional_multiplier
	var maintenance_effectiveness: float = 0.0
	if effective_maintenance > 0.0:
		maintenance_effectiveness = effective_maintenance / (effective_maintenance + effective_half_sat)
	var effective_fire_threshold: float = maxf(0.15, 0.30 - 0.05 * fire_level + extra_fire_pressure)
	var effective_fire_damage: float = fire_damage_fraction + PREMIUM_FIRE_DAMAGE * last_premium_share
	var fire_event: bool = maintenance_effectiveness < effective_fire_threshold
	if fire_event:
		tree_stock = clampf(tree_stock * (1.0 - effective_fire_damage), 0.0, carrying_capacity)
	return {"fire_event": fire_event, "tree_stock": tree_stock}

func serialize() -> Dictionary:
	return {"tree_stock": tree_stock, "fire_damage_fraction": fire_damage_fraction, "prev_income": prev_income, "prev_prev_income": prev_prev_income, "hardwood_unlocked": hardwood_unlocked, "last_logging_intensity": last_logging_intensity, "last_premium_share": last_premium_share}

func deserialize(data: Dictionary) -> void:
	tree_stock = float(data.get("tree_stock", tree_stock))
	fire_damage_fraction = float(data.get("fire_damage_fraction", fire_damage_fraction))
	prev_income = float(data.get("prev_income", prev_income))
	prev_prev_income = float(data.get("prev_prev_income", prev_prev_income))
	hardwood_unlocked = bool(data.get("hardwood_unlocked", hardwood_unlocked))
	last_logging_intensity = float(data.get("last_logging_intensity", last_logging_intensity))
	last_premium_share = float(data.get("last_premium_share", last_premium_share))
