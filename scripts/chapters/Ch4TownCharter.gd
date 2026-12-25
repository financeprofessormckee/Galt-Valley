class_name Ch4TownCharter
extends RefCounted

const Thresholds := preload("res://scripts/chapters/ChapterThresholds.gd")

# Chapter 4 — "The Town Charter" (terminal capstone: central-planning equilibrium exam)
const CH4_DEADLINE_SEASONS: int = 16           # longest deadline — room to recover a crippled economy
const CH4_TRUST_SUCCESS_MIN: float = 40.0      # "trust held" (moderate difficulty)
const CH4_TRUST_PARTIAL_MIN: float = 25.0
const CH4_RESOURCE_MIN: float = 20.0           # no-collapse floor (reuses RESOURCE_MIN semantics)
# Primary "central-planning exam" check: AVERAGE of the 3 committee satisfactions. Uses the average
# (not a per-committee floor) because fishery satisfaction structurally oscillates ~19-27 from the
# seasonal income swing even on a maxed valley, so an "all three >= N" floor would fail good runs on
# deadline parity. On a healthy endgame the average sits ~37-42, so 30 clears competent play with
# margin while still requiring broadly-content committees. Balance-harness verified.
const CH4_SAT_AVG_PRIMARY_MIN: float = 30.0
const CH4_SAT_OPTIONAL: float = 14.0           # per-committee satisfaction healthy (optional detail)
const CH4_SOIL_OPTIONAL: float = 30.0          # farm soil healthy (optional)
const CH4_RESERVE_OPTIONAL: float = 30.0
const CH4_STRONG_TRUST_OPTIONAL: float = 65.0
const CH4_SUCCESS_BONUS_MULT: float = 1.10     # success: permanent town-wide income boost
const CH4_REVOKE_MULT: float = 0.75            # failure (charter revoked): permanent austerity


static func ui_state(model) -> Dictionary:
	var snap: Dictionary = model.last_snapshot
	var eval: Dictionary = model.last_evaluation
	if eval.is_empty():
		eval = evaluate(model, snap, false)
	var warnings: Array = []
	if model.is_active():
		if float(snap.get("trust", 0.0)) < CH4_TRUST_SUCCESS_MIN:
			warnings.append("Trust is below the charter-review threshold (40).")
		if float(snap.get("fish_stock", 0.0)) < CH4_RESOURCE_MIN:
			warnings.append("Fish stock is near collapse — the county notes a burned-out fishery.")
		if float(snap.get("forest_health", 0.0)) < CH4_RESOURCE_MIN:
			warnings.append("Forest health is near collapse — the county notes a burned-out forest.")
		if not bool(snap.get("all_savings_nonneg", false)):
			warnings.append("A sector is still in debt. Compounded arrears weigh against the charter.")
		if float(snap.get("reserve_fund", 0.0)) < 0.0:
			warnings.append("The town reserve is in the red.")
	var message: String = ""
	if not model.is_active():
		match model.status:
			"success": message = "The county reaffirms Galt Valley's charter. The town governs itself, on solid ground."
			"partial": message = "The charter survives on probation — the county keeps a file open on the valley."
			"failure": message = "The charter is revoked. Galt Valley becomes an unincorporated territory, and austerity sets in."
	var outcome_summary: Dictionary = {}
	if not model.is_active() and not model.last_outcome.is_empty():
		outcome_summary = {
			"outcome": String(model.last_outcome.get("outcome", model.status)),
			"trust_delta_applied": float(model.last_outcome.get("trust_delta", 0.0)),
			"stability_pass_count": int(eval.get("stability_pass_count", 0)),
			"stability_total": 6,
			"seats_gained": 0,
			"seats_required": 0,
			"charter_income_multiplier": float(model.last_outcome.get("charter_income_multiplier", 1.0)),
			"charter_reserve_wipe": bool(model.last_outcome.get("charter_reserve_wipe", false)),
		}
	var description: String = "The county sends notice: after years of fire, collapse, and emergency oversight, Galt Valley's legal charter is under review. Bring the whole valley to a healthy, self-sustaining equilibrium — trust held, no sector collapsing, every sector out of debt, the town solvent — before the review closes, or the charter is revoked."
	if bool(model.flags.get("mine_shoestring", false)) or bool(model.flags.get("mine_scaled_back", false)) or bool(model.flags.get("hotel_budget_motel", false)) or bool(model.flags.get("hotel_scaled_back", false)):
		description = "The county's charter review lands at the worst time: with a shoestring mine and a downgraded resort, the tax base is crippled. Saving the charter now means brutal austerity — pushing the farm, fishery, and forest just to clear debts and keep the town solvent before the review closes."
	elif bool(model.flags.get("mine_corporate_backing", false)) and bool(model.flags.get("hotel_eco_resort", false)):
		description = "With a full mine and a luxury eco-resort anchoring the economy, the county's charter review looks like a formality — but it still demands the books balanced, the sectors healthy, and the town solvent before it closes. Finish what you started."
	return {
		"title": "Chapter 4: The Town Charter",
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
	var trust_v: float = float(snapshot.get("trust", 0.0))
	var fish: float = float(snapshot.get("fish_stock", 0.0))
	var trees: float = float(snapshot.get("forest_health", 0.0))
	var reserve: float = float(snapshot.get("reserve_fund", 0.0))
	var savings_nonneg: bool = bool(snapshot.get("all_savings_nonneg", false))
	var fs: float = float(snapshot.get("fishery_satisfaction", 0.0))
	var fos: float = float(snapshot.get("forest_satisfaction", 0.0))
	var ms: float = float(snapshot.get("mine_satisfaction", 0.0))
	var soil: float = float(snapshot.get("soil_fertility", 0.0))
	var solvent: bool = reserve >= 0.0
	var sat_avg: float = (fs + fos + ms) / 3.0
	var sats_ok: bool = sat_avg >= CH4_SAT_AVG_PRIMARY_MIN
	var primary: Array = [
		{"id": "trust_min", "label": "Hold town trust", "current": trust_v, "target": CH4_TRUST_SUCCESS_MIN, "status": model._obj_status(trust_v, CH4_TRUST_SUCCESS_MIN, Thresholds.WARN_TRUST, deadline_reached)},
		{"id": "fish_stock", "label": "Avoid fish stock collapse", "current": fish, "target": CH4_RESOURCE_MIN, "status": model._obj_status(fish, CH4_RESOURCE_MIN, Thresholds.WARN_RESOURCE, deadline_reached)},
		{"id": "forest_stock", "label": "Avoid forest collapse", "current": trees, "target": CH4_RESOURCE_MIN, "status": model._obj_status(trees, CH4_RESOURCE_MIN, Thresholds.WARN_RESOURCE, deadline_reached)},
		{"id": "savings_nonneg", "label": "Clear every sector's debt", "current": (1.0 if savings_nonneg else 0.0), "target": 1.0, "status": ("complete" if savings_nonneg else ("failed" if deadline_reached else "incomplete"))},
		{"id": "town_solvent", "label": "Keep the town reserve solvent", "current": reserve, "target": 0.0, "status": ("complete" if solvent else ("failed" if deadline_reached else "incomplete"))},
		{"id": "committees_content", "label": "Keep committees broadly satisfied (avg)", "current": sat_avg, "target": CH4_SAT_AVG_PRIMARY_MIN, "status": model._obj_status(sat_avg, CH4_SAT_AVG_PRIMARY_MIN, CH4_SAT_AVG_PRIMARY_MIN, deadline_reached)},
	]
	var optional: Array = [
		{"id": "fishery_sat", "label": "Keep fishery committee satisfied", "current": fs, "target": CH4_SAT_OPTIONAL, "status": ("complete" if fs >= CH4_SAT_OPTIONAL else "incomplete")},
		{"id": "forest_sat", "label": "Keep forest committee satisfied", "current": fos, "target": CH4_SAT_OPTIONAL, "status": ("complete" if fos >= CH4_SAT_OPTIONAL else "incomplete")},
		{"id": "mine_sat", "label": "Keep mine committee satisfied", "current": ms, "target": CH4_SAT_OPTIONAL, "status": ("complete" if ms >= CH4_SAT_OPTIONAL else "incomplete")},
		{"id": "soil_health", "label": "Keep farm soil healthy", "current": soil, "target": CH4_SOIL_OPTIONAL, "status": ("complete" if soil >= CH4_SOIL_OPTIONAL else "incomplete")},
		{"id": "reserve_cushion", "label": "Build a healthy reserve", "current": reserve, "target": CH4_RESERVE_OPTIONAL, "status": ("complete" if reserve >= CH4_RESERVE_OPTIONAL else "incomplete")},
		{"id": "strong_trust", "label": "End with strong public confidence", "current": trust_v, "target": CH4_STRONG_TRUST_OPTIONAL, "status": ("complete" if trust_v >= CH4_STRONG_TRUST_OPTIONAL else "incomplete")},
	]
	var stability_pass: int = 0
	if trust_v >= CH4_TRUST_SUCCESS_MIN: stability_pass += 1
	if fish >= CH4_RESOURCE_MIN: stability_pass += 1
	if trees >= CH4_RESOURCE_MIN: stability_pass += 1
	if savings_nonneg: stability_pass += 1
	if solvent: stability_pass += 1
	if sats_ok: stability_pass += 1
	var all_primary: bool = stability_pass == 6
	# Partial: town held together but one pillar slipped, and trust stayed above the partial floor.
	var would_partial: bool = (not all_primary) and trust_v >= CH4_TRUST_PARTIAL_MIN and stability_pass >= 5
	return {
		"primary": primary,
		"optional": optional,
		"stability_pass_count": stability_pass,
		"all_primary_pass": all_primary,
		"would_success": all_primary,
		"would_partial": would_partial,
	}


static func outcome(eval: Dictionary) -> Dictionary:
	if bool(eval.get("would_success", false)):
		return {"outcome": "success", "trust_delta": 5.0, "charter_income_multiplier": CH4_SUCCESS_BONUS_MULT, "charter_reserve_wipe": false, "message": "The county reaffirms the charter. The valley governs itself.", "flags": {"charter_saved": true}}
	if bool(eval.get("would_partial", false)):
		return {"outcome": "partial", "trust_delta": -2.0, "charter_income_multiplier": 1.0, "charter_reserve_wipe": false, "message": "The charter survives on probation.", "flags": {"charter_probation": true}}
	return {"outcome": "failure", "trust_delta": -8.0, "charter_income_multiplier": CH4_REVOKE_MULT, "charter_reserve_wipe": true, "message": "The charter is revoked. Galt Valley becomes an unincorporated territory.", "flags": {"charter_revoked": true}}
