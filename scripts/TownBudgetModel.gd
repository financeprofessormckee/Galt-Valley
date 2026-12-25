class_name TownBudgetModel
extends RefCounted

const MIN_TAX_RATE: float = 0.10
const MAX_TAX_RATE: float = 0.30

func compute_tax_rate(trust: float) -> float:
	return MIN_TAX_RATE + (MAX_TAX_RATE - MIN_TAX_RATE) * (trust / 100.0)

func update_year(total_income: float, trust: float) -> Dictionary:
	var tax_rate: float = compute_tax_rate(trust)
	var tax_revenue: float = total_income * tax_rate
	return {
		"tax_revenue": tax_revenue,
		"tax_rate": tax_rate,
	}
