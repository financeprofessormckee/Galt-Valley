class_name Ch0FarmSolvency
extends RefCounted

# Chapter 0 — "The Mayor's Request" (debt-payoff prologue)
const CH0_DEADLINE_SEASONS: int = 4
const CH0_DEBT_CLEAR_TARGET: float = 0.0
# Balance pass (2026-06): softened the success optionals. With soil starting at 10 and only
# 4 seasons (most spent farming to clear the $40 debt), soil>=30 + $20 cushion + 2 other
# visits was unreachable, capping even focused play at "partial". Lowered so a player who
# clears the debt with a buffer, keeps soil decent, and meets one other local earns success.
const CH0_CUSHION_OPTIONAL: float = 15.0
const CH0_SOIL_OPTIONAL: float = 18.0
const CH0_DISTINCT_OTHER_VISITS_OPTIONAL: int = 1
const CH0_MAYOR_NPC_ID: String = "civic_mayor"


static func mayor_visited(model) -> bool:
	return model.npcs_visited.has(CH0_MAYOR_NPC_ID)


static func distinct_other_visits(model) -> int:
	# Count distinct NPCs visited, excluding the Mayor (her visit is its own primary objective).
	var n: int = 0
	for k in model.npcs_visited:
		if String(k) != CH0_MAYOR_NPC_ID:
			n += 1
	return n


static func ui_state(model) -> Dictionary:
	var snap: Dictionary = model.last_snapshot
	var eval: Dictionary = model.last_evaluation
	if eval.is_empty():
		eval = evaluate(model, snap, false)
	var farm_savings: float = float(snap.get("farm_savings", 0.0))
	var warnings: Array = []
	if model.is_active():
		if farm_savings < CH0_DEBT_CLEAR_TARGET:
			warnings.append("Farm savings still in the red. Debt interest compounds each season.")
		var seasons_left: int = model.deadline_seasons - model.elapsed_seasons
		if seasons_left <= 1 and not mayor_visited(model):
			warnings.append("The Mayor hasn't been spoken with. Visit her before the year ends.")
		if seasons_left <= 1 and farm_savings < CH0_DEBT_CLEAR_TARGET:
			warnings.append("Final season — debt must be cleared this turn or the prologue fails.")
	var message: String = ""
	if not model.is_active():
		match model.status:
			"success": message = "You kept the farm. The Mayor smiles, then asks for more."
			"partial": message = "Debt cleared, but barely. The Mayor will still take it to the caretakers."
			"failure": message = "The farm survives only on the Mayor's intervention. Trust frays."
	var outcome_summary: Dictionary = {}
	if not model.is_active() and not model.last_outcome.is_empty():
		outcome_summary = {
			"outcome": String(model.last_outcome.get("outcome", model.status)),
			"trust_delta_applied": float(model.last_outcome.get("trust_delta", 0.0)),
			"stability_pass_count": int(eval.get("stability_pass_count", 0)),
			"stability_total": 2,
			"seats_gained": 0,
			"seats_required": 0,
			"final_farm_savings": farm_savings,
			"mayor_visited": mayor_visited(model),
		}
	return {
		"title": "Chapter 0: The Mayor's Request",
		"description": "Mayor Ruth Calder visits at dawn. The caretaker administration is calling in $40 of back taxes; if you can't clear it by year's end, the farm is forfeit. Save the farm — prove a local can stand on their own feet — and she'll have something to take to the caretakers.",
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
	var farm_savings: float = float(snapshot.get("farm_savings", 0.0))
	var soil: float = float(snapshot.get("soil_fertility", 0.0))
	var mayor_seen: bool = mayor_visited(model)
	var other_visits: int = distinct_other_visits(model)
	var debt_cleared: bool = farm_savings >= CH0_DEBT_CLEAR_TARGET
	var primary: Array = [
		{
			"id": "clear_debt",
			"label": "Clear farm debt",
			"current": farm_savings,
			"target": CH0_DEBT_CLEAR_TARGET,
			"status": ("complete" if debt_cleared else ("failed" if deadline_reached else ("warning" if farm_savings < -20.0 else "incomplete"))),
		},
		{
			"id": "visit_mayor",
			"label": "Visit Mayor Ruth Calder",
			"current": (1.0 if mayor_seen else 0.0),
			"target": 1.0,
			"status": ("complete" if mayor_seen else ("failed" if deadline_reached else "incomplete")),
		},
	]
	var optional: Array = [
		{
			"id": "cushion",
			"label": "End with cash cushion",
			"current": farm_savings,
			"target": CH0_CUSHION_OPTIONAL,
			"status": ("complete" if farm_savings >= CH0_CUSHION_OPTIONAL else "incomplete"),
		},
		{
			"id": "soil_health",
			"label": "Keep soil fertility healthy",
			"current": soil,
			"target": CH0_SOIL_OPTIONAL,
			"status": ("complete" if soil >= CH0_SOIL_OPTIONAL else "incomplete"),
		},
		{
			"id": "other_visits",
			"label": "Meet other locals",
			"current": float(other_visits),
			"target": float(CH0_DISTINCT_OTHER_VISITS_OPTIONAL),
			"status": ("complete" if other_visits >= CH0_DISTINCT_OTHER_VISITS_OPTIONAL else "incomplete"),
		},
	]
	var stability_pass: int = 0
	if debt_cleared: stability_pass += 1
	if mayor_seen: stability_pass += 1
	var all_primary: bool = debt_cleared and mayor_seen
	var all_optional: bool = (farm_savings >= CH0_CUSHION_OPTIONAL) and (soil >= CH0_SOIL_OPTIONAL) and (other_visits >= CH0_DISTINCT_OTHER_VISITS_OPTIONAL)
	return {
		"primary": primary,
		"optional": optional,
		"stability_pass_count": stability_pass,
		"all_primary_pass": all_primary,
		"would_success": all_primary and all_optional,
		"would_partial": all_primary and not all_optional,
	}


static func outcome(eval: Dictionary) -> Dictionary:
	if bool(eval.get("would_success", false)):
		return {"outcome": "success", "trust_delta": 3.0, "message": "Farm saved with room to spare. The Mayor has her demonstration.", "flags": {"farm_saved_clean": true, "farm_saved": true}}
	if bool(eval.get("would_partial", false)):
		return {"outcome": "partial", "trust_delta": 0.0, "message": "Debt cleared, but barely.", "flags": {"farm_saved": true}}
	return {"outcome": "failure", "trust_delta": -3.0, "message": "The Mayor covers the gap herself. The farm survives, but on borrowed credibility.", "flags": {"mayor_disappointed": true}}
