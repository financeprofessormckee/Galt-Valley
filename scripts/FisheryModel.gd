class_name FisheryModel
extends RefCounted

var fish_stock: float = 50.0
var carrying_capacity: float = 1000.0
var intrinsic_growth_rate: float = 0.3
var corruption_level: float = 0.2
var enforcement_base_multiplier: float = 0.5
var fish_price: float = 1.0
var natural_restock_rate: float = 8.0
var stock_floor: float = 0.0
var prev_income: float = 0.0
var prev_prev_income: float = 0.0
var premium_unlocked: bool = false

const BASE_INTENSITY := 0.25
const ALPHA_INCOME   := 0.50
const BETA_DISSAT    := 0.40
const GAMMA_TRUST    := 0.30
const MAX_INTENSITY  := 0.85
const MIN_INTENSITY  := 0.00

const BASE_PREM      := 0.10
const ALPHA_PREM     := 0.50
const BETA_PREM      := 0.35
const GAMMA_PREM     := 0.40
const MAX_PREM       := 0.80
const PREMIUM_PRICE_MULT    := 2.2
const PREMIUM_GROWTH_DRAG   := 0.50
const PREMIUM_CORRUPTION    := 0.50

const PLAYER_EXTRACT_AMOUNT: float = 5.0
const PLAYER_EXTRACT_PRICE:  float = 12.0

func apply_player_extract() -> Dictionary:
	var amount: float = minf(PLAYER_EXTRACT_AMOUNT, fish_stock)
	fish_stock -= amount
	var income: float = (amount / PLAYER_EXTRACT_AMOUNT) * PLAYER_EXTRACT_PRICE * fish_price
	return {"stock_delta": amount, "income": income}

func update_year(fish_satisfaction: float, trust: float, enforcement_spending: float, institutional_multiplier: float, hab_level: int = 0, enf_level: int = 0, extra_illegal_pressure: float = 0.0, extra_restock: float = 0.0, income_multiplier: float = 1.0, gear_level: int = 0, premium_event_mult: float = 1.0, committee_profile: Dictionary = {}) -> Dictionary:
	var income_delta_norm := 0.0
	if prev_prev_income > 0.0:
		income_delta_norm = (prev_income - prev_prev_income) / prev_prev_income
	var income_pressure   := maxf(0.0, -income_delta_norm)
	var dissat_pressure   := (100.0 - fish_satisfaction) / 100.0
	var trust_restraint   := trust / 100.0
	var worker_pressure   := dissat_pressure  # MVPv6 proxy
	var base_int := BASE_INTENSITY + ALPHA_INCOME * income_pressure + BETA_DISSAT * dissat_pressure - GAMMA_TRUST * trust_restraint
	var resource_stress := clampf((0.70 - fish_stock / carrying_capacity) / 0.70, 0.0, 1.0)
	var ext_bias    := float(committee_profile.get("extraction_bias_pp", 0.0)) / 100.0
	var stress_res  := resource_stress * float(committee_profile.get("resource_stress_restraint_pp", 0.0)) / 100.0
	var income_resp := income_pressure * float(committee_profile.get("income_pressure_response_pp", 0.0)) / 100.0
	var worker_resp := worker_pressure * float(committee_profile.get("worker_pressure_response_pp", 0.0)) / 100.0
	var trust_resp  := trust_restraint * float(committee_profile.get("trust_restraint_pp", 0.0)) / 100.0
	var harvest_intensity := clampf(base_int + ext_bias - stress_res + income_resp + worker_resp - trust_resp, MIN_INTENSITY, MAX_INTENSITY)
	var premium_share: float = 0.0
	if premium_unlocked:
		premium_share = clampf(
			BASE_PREM + ALPHA_PREM * income_pressure + BETA_PREM * dissat_pressure - GAMMA_PREM * trust_restraint,
			0.0, MAX_PREM
		)

	var quota := fish_stock * harvest_intensity

	var enforcement_multiplier: float = maxf(0.2, 0.5 - 0.1 * enf_level)
	var enf_input: float = trust * enforcement_spending
	var enforcement_effectiveness: float = enf_input / (enf_input + enforcement_multiplier) if enf_input > 0.0 else 0.0

	var effective_corruption: float = corruption_level * (1.0 + PREMIUM_CORRUPTION * premium_share) + extra_illegal_pressure
	var illegal_harvest: float = quota * effective_corruption * (1.0 - enforcement_effectiveness)
	var total_harvest: float = minf(quota + illegal_harvest, fish_stock)
	var effective_restock_rate: float = 8.0 + 6.0 * hab_level + extra_restock
	var effective_growth_rate: float = intrinsic_growth_rate * (1.0 - PREMIUM_GROWTH_DRAG * premium_share)
	var growth: float = effective_growth_rate * fish_stock * (1.0 - fish_stock / carrying_capacity) + effective_restock_rate

	fish_stock = clampf(fish_stock + growth - total_harvest, 0.0, carrying_capacity)
	if stock_floor > 0.0 and fish_stock < stock_floor:
		fish_stock = stock_floor

	var gear_multiplier: float = 1.0 + 0.05 * gear_level
	var staple_harvest:  float = total_harvest * (1.0 - premium_share)
	var premium_harvest: float = total_harvest * premium_share
	var staple_income:   float = staple_harvest  * fish_price * income_multiplier * gear_multiplier
	var premium_income:  float = premium_harvest * fish_price * PREMIUM_PRICE_MULT * income_multiplier * gear_multiplier * premium_event_mult
	var income: float = staple_income + premium_income
	prev_prev_income = prev_income
	prev_income = income

	return {
		"fish_stock": fish_stock,
		"growth": growth,
		"total_harvest": total_harvest,
		"illegal_harvest": illegal_harvest,
		"income": income,
		"staple_income": staple_income,
		"premium_income": premium_income,
		"premium_share": premium_share,
		"collapse": fish_stock <= carrying_capacity * 0.05,
		"harvest_intensity": harvest_intensity,
		"breakdown": {"base": base_int, "extraction_bias": ext_bias, "stress_restraint": stress_res, "income_response": income_resp, "worker_response": worker_resp, "trust_restraint": trust_resp, "final": harvest_intensity},
	}

func serialize() -> Dictionary:
	return {"fish_stock": fish_stock, "stock_floor": stock_floor, "prev_income": prev_income, "prev_prev_income": prev_prev_income, "premium_unlocked": premium_unlocked}

func deserialize(data: Dictionary) -> void:
	fish_stock = float(data.get("fish_stock", fish_stock))
	stock_floor = float(data.get("stock_floor", stock_floor))
	prev_income = float(data.get("prev_income", prev_income))
	prev_prev_income = float(data.get("prev_prev_income", prev_prev_income))
	premium_unlocked = bool(data.get("premium_unlocked", premium_unlocked))
