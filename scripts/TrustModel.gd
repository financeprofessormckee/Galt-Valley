class_name TrustModel
extends RefCounted

const MAYOR_INFLUENCE_CAP: float = 2.0

var trust: float = 0.0

func get_multiplier() -> float:
	return 0.5 + (trust / 200.0)

func apply_player_action_delta(amount: float) -> float:
	var before: float = trust
	trust = clampf(trust + amount, 0.0, 100.0)
	return trust - before

func update_year(surplus: float, fish_collapsed: bool, fire_triggered: bool,
		fish_stock: float, fish_k: float,
		forest_stock: float, forest_k: float,
		public_works_bonus: float = 0.0,
		mayor_affection: float = 0.0) -> Dictionary:
	var surplus_delta  := 1.0 if surplus > 0.0 else -1.0
	var collapse_delta := -5.0 if fish_collapsed else 0.0
	var fire_delta     := -4.0 if fire_triggered else 0.0
	var fish_delta     := -2.0 if fish_stock < 0.3 * fish_k else 0.0
	var forest_delta   := -1.0 if forest_stock < 0.3 * forest_k else 0.0
	var ecology_delta  := 1.0 if (fish_stock > 0.7 * fish_k and forest_stock > 0.7 * forest_k) else 0.0
	var mayor_delta    := (clampf(mayor_affection, 0.0, 100.0) / 100.0) * MAYOR_INFLUENCE_CAP
	trust += surplus_delta + collapse_delta + fire_delta + fish_delta + forest_delta + ecology_delta + public_works_bonus + mayor_delta
	trust = clampf(trust, 0.0, 100.0)
	return {
		"trust": trust,
		"institutional_multiplier": get_multiplier(),
		"surplus_delta": surplus_delta,
		"collapse_delta": collapse_delta,
		"fire_delta": fire_delta,
		"fish_low_delta": fish_delta,
		"forest_low_delta": forest_delta,
		"ecology_delta": ecology_delta,
		"works_delta": public_works_bonus,
		"mayor_delta": mayor_delta,
	}

func serialize() -> Dictionary:
	return {"trust": trust}

func deserialize(data: Dictionary) -> void:
	trust = float(data.get("trust", trust))
