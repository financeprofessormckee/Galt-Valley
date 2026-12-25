class_name Ch3HotelResort
extends RefCounted

const Thresholds := preload("res://scripts/chapters/ChapterThresholds.gd")

# Chapter 3 — "The Eco-Resort" (love interest's luxury resort vs "Budget Motel" fail-forward)
const CH3_DEADLINE_SEASONS: int = 12
const CH3_TRUST_SUCCESS_MIN: float = 60.0
const CH3_RESOURCE_MIN: float = 250.0          # fish/forest "healthy valley" floor (K = 1000)
const CH3_CONSTRUCTION_PARTIAL_MIN: float = 60.0
const CH3_STRONG_TRUST_OPTIONAL: float = 75.0
const CH3_RESERVE_OPTIONAL: float = 30.0
const CH3_ENV_PRIMARY_MIN: float = 0.45
const CH3_DEMAND_LUXURY: float = 1.25          # success: permanent demand boost
const CH3_DEMAND_MODEST: float = 1.0           # partial (reopened shaky): no change
const CH3_DEMAND_SCALED: float = 0.7           # partial (scaled back): force-open, reduced
const CH3_DEMAND_MOTEL: float = 0.4            # failure (Budget Motel): force-open, slashed


static func ui_state(model) -> Dictionary:
	var snap: Dictionary = model.last_snapshot
	var eval: Dictionary = model.last_evaluation
	if eval.is_empty():
		eval = evaluate(model, snap, false)
	var hotel_active: bool = bool(snap.get("hotel_active", false))
	var construction: float = float(snap.get("hotel_construction", 0.0))
	var env: float = float(snap.get("env_quality", 0.0))
	var warnings: Array = []
	if model.is_active():
		var seasons_left: int = model.deadline_seasons - model.elapsed_seasons
		if not hotel_active:
			if model.elapsed_seasons > 0 and seasons_left > 0:
				var pace: float = construction / float(model.elapsed_seasons)
				if pace * float(seasons_left) < (100.0 - construction):
					warnings.append("At the current pace of construction, the resort will not open before the company's window closes.")
			if seasons_left <= 1 and construction < CH3_CONSTRUCTION_PARTIAL_MIN:
				warnings.append("Final season — without more progress, the luxury funding is pulled and a budget motel opens instead.")
		if float(snap.get("trust", 0.0)) < CH3_TRUST_SUCCESS_MIN:
			warnings.append("Trust is below the luxury-resort threshold (60).")
		if float(snap.get("fish_stock", 0.0)) < CH3_RESOURCE_MIN:
			warnings.append("Fish stock is below the healthy-valley target — the resort's backers watch the water.")
		if float(snap.get("forest_health", 0.0)) < CH3_RESOURCE_MIN:
			warnings.append("Forest health is below the healthy-valley target — the resort's backers watch the treeline.")
		if env < CH3_ENV_PRIMARY_MIN:
			warnings.append("The valley is not pristine enough for the luxury tier (environmental quality target: 0.45).")
	var message: String = ""
	if not model.is_active():
		match model.status:
			"success": message = "The company signs. A luxury eco-resort opens above a valley worth showing off."
			"partial":
				if bool(model.flags.get("hotel_scaled_back", false)):
					message = "The window closed before the resort was finished, but the progress was enough to open on scaled-back terms."
				else:
					message = "The resort opens, but the valley wasn't pristine enough for the premium tier. The backers keep a wary eye."
			"failure": message = "The corporate funding walks. The love interest stays, but runs a stressful, downgraded budget motel."
	var outcome_summary: Dictionary = {}
	if not model.is_active() and not model.last_outcome.is_empty():
		outcome_summary = {
			"outcome": String(model.last_outcome.get("outcome", model.status)),
			"trust_delta_applied": float(model.last_outcome.get("trust_delta", 0.0)),
			"stability_pass_count": int(eval.get("stability_pass_count", 0)),
			"stability_total": 4,
			"seats_gained": 0,
			"seats_required": 0,
			"hotel_active": hotel_active,
			"final_env_quality": env,
			"demand_multiplier": float(model.last_outcome.get("hotel_demand_multiplier", 0.0)),
		}
	var description: String = "The mine settled, a new face is in the valley: a resort developer — and, if you play it right, more than that. Their corporate backers will fund a full luxury eco-resort, but only over a town people trust and a valley kept pristine. Open the resort, hold trust high, and keep the fishery and forest healthy before the funding window closes."
	if bool(model.flags.get("mine_corporate_backing", false)):
		description = "With the mine roaring at full scale and the region buzzing, the resort developer's backers are eager. Fund the eco-resort, keep trust high and the valley pristine, and the valley gains its second anchor industry — and you, perhaps, gain something more."
	elif bool(model.flags.get("mine_shoestring", false)) or bool(model.flags.get("mine_scaled_back", false)):
		description = "The mine limped back on a shoestring, so tourism is the valley's real lifeline now. The resort developer believes in the place — but with budgets this tight, courting their corporate backing while keeping the valley pristine is a genuine gamble."
	return {
		"title": "Chapter 3: The Eco-Resort",
		"description": description,
		"status": model.status,
		"elapsed_seasons": model.elapsed_seasons,
		"deadline_seasons": model.deadline_seasons,
		"objectives": eval.get("primary", []),
		"optional": eval.get("optional", []),
		"warnings": warnings,
		"message": message,
		"outcome_summary": outcome_summary,
	}


static func evaluate(model, snapshot: Dictionary, deadline_reached: bool) -> Dictionary:
	var hotel_active: bool = bool(snapshot.get("hotel_active", false))
	var construction: float = float(snapshot.get("hotel_construction", 0.0))
	var trust_v: float = float(snapshot.get("trust", 0.0))
	var fish: float = float(snapshot.get("fish_stock", 0.0))
	var trees: float = float(snapshot.get("forest_health", 0.0))
	var env: float = float(snapshot.get("env_quality", 0.0))
	var reserve: float = float(snapshot.get("reserve_fund", 0.0))
	var savings_nonneg: bool = bool(snapshot.get("all_savings_nonneg", false))
	var primary: Array = [
		{"id": "open_resort", "label": "Open the eco-resort", "current": (100.0 if hotel_active else construction), "target": 100.0, "status": ("complete" if hotel_active else ("failed" if deadline_reached else "incomplete"))},
		{"id": "trust_min", "label": "Hold high town trust", "current": trust_v, "target": CH3_TRUST_SUCCESS_MIN, "status": model._obj_status(trust_v, CH3_TRUST_SUCCESS_MIN, Thresholds.WARN_TRUST, deadline_reached)},
		{"id": "fish_stock", "label": "Keep the fishery healthy", "current": fish, "target": CH3_RESOURCE_MIN, "status": model._obj_status(fish, CH3_RESOURCE_MIN, Thresholds.WARN_RESOURCE, deadline_reached)},
		{"id": "forest_stock", "label": "Keep the forest healthy", "current": trees, "target": CH3_RESOURCE_MIN, "status": model._obj_status(trees, CH3_RESOURCE_MIN, Thresholds.WARN_RESOURCE, deadline_reached)},
		{"id": "env_pristine", "label": "Keep the valley pristine", "current": env, "target": CH3_ENV_PRIMARY_MIN, "status": model._obj_status(env, CH3_ENV_PRIMARY_MIN, 0.55, deadline_reached)},
	]
	var optional: Array = [
		{"id": "reserve_healthy", "label": "Keep a healthy reserve fund", "current": reserve, "target": CH3_RESERVE_OPTIONAL, "status": ("complete" if reserve >= CH3_RESERVE_OPTIONAL else "incomplete")},
		{"id": "strong_trust", "label": "End with exceptional public confidence", "current": trust_v, "target": CH3_STRONG_TRUST_OPTIONAL, "status": ("complete" if trust_v >= CH3_STRONG_TRUST_OPTIONAL else "incomplete")},
		{"id": "savings_nonneg", "label": "Keep every sector out of debt", "current": (1.0 if savings_nonneg else 0.0), "target": 1.0, "status": ("complete" if savings_nonneg else "incomplete")},
	]
	var stability_pass: int = 0
	if trust_v >= CH3_TRUST_SUCCESS_MIN: stability_pass += 1
	if fish >= CH3_RESOURCE_MIN: stability_pass += 1
	if trees >= CH3_RESOURCE_MIN: stability_pass += 1
	if env >= CH3_ENV_PRIMARY_MIN: stability_pass += 1
	var all_primary: bool = hotel_active and stability_pass == 4
	# Partial paths: opened but a stability floor slipped, or not opened with real construction progress.
	var would_partial: bool = (hotel_active and stability_pass < 4) or (not hotel_active and construction >= CH3_CONSTRUCTION_PARTIAL_MIN)
	return {
		"primary": primary,
		"optional": optional,
		"stability_pass_count": stability_pass,
		"all_primary_pass": all_primary,
		"would_success": all_primary,
		"would_partial": would_partial,
		"hotel_active": hotel_active,
		"construction": construction,
	}


static func outcome(eval: Dictionary) -> Dictionary:
	var hotel_active: bool = bool(eval.get("hotel_active", false))
	if bool(eval.get("would_success", false)):
		return {"outcome": "success", "trust_delta": 5.0, "hotel_demand_multiplier": CH3_DEMAND_LUXURY, "hotel_force_open": false, "message": "The company signs. A luxury eco-resort opens.", "flags": {"hotel_eco_resort": true}}
	if bool(eval.get("would_partial", false)):
		if hotel_active:
			return {"outcome": "partial", "trust_delta": -2.0, "hotel_demand_multiplier": CH3_DEMAND_MODEST, "hotel_force_open": false, "message": "The resort opens, but not at the premium tier.", "flags": {"hotel_resort_shaky": true}}
		return {"outcome": "partial", "trust_delta": -2.0, "hotel_demand_multiplier": CH3_DEMAND_SCALED, "hotel_force_open": true, "message": "The resort opens on scaled-back terms.", "flags": {"hotel_scaled_back": true}}
	return {"outcome": "failure", "trust_delta": -8.0, "hotel_demand_multiplier": CH3_DEMAND_MOTEL, "hotel_force_open": true, "message": "The corporate funding walks. A budget motel opens in its place.", "flags": {"hotel_budget_motel": true}}
