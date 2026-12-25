class_name Ch2MineReopening
extends RefCounted

const Thresholds := preload("res://scripts/chapters/ChapterThresholds.gd")

# Chapter 2 — "The Company's Deadline" (mine reopening race)
const CH2_DEADLINE_SEASONS: int = 12
const CH2_REPAIR_PARTIAL_MIN: float = 60.0
const CH2_CAPACITY_OPTIONAL: float = 90.0
const CH2_SCALED_CEILING: float = 70.0
const CH2_SHOESTRING_CEILING: float = 40.0


static func ui_state(model) -> Dictionary:
	var snap: Dictionary = model.last_snapshot
	var eval: Dictionary = model.last_evaluation
	if eval.is_empty():
		eval = evaluate(model, snap, false)
	var mine_open: bool = bool(snap.get("mine_open", false))
	var repair: float = float(snap.get("repair_progress", 0.0))
	var warnings: Array = []
	if model.is_active():
		var seasons_left: int = model.deadline_seasons - model.elapsed_seasons
		if not mine_open:
			if model.elapsed_seasons > 0 and seasons_left > 0:
				var pace: float = repair / float(model.elapsed_seasons)
				if pace * float(seasons_left) < (100.0 - repair):
					warnings.append("At the current pace of legal progress, the company's deadline will be missed.")
			if seasons_left <= 1 and repair < CH2_REPAIR_PARTIAL_MIN:
				warnings.append("Final season — without a legal breakthrough, the company walks and the mine opens on a shoestring.")
		if float(snap.get("trust", 0.0)) < Thresholds.WARN_TRUST:
			warnings.append("Trust is below the chapter viability threshold.")
		if float(snap.get("fish_stock", 0.0)) < Thresholds.WARN_RESOURCE:
			warnings.append("Fish stock is near collapse.")
		if float(snap.get("forest_health", 0.0)) < Thresholds.WARN_RESOURCE:
			warnings.append("Forest health is near collapse.")
	var message: String = ""
	if not model.is_active():
		match model.status:
			"success": message = "The company signs. Crews and capital roll into the valley — the mine reopens at full scale."
			"partial":
				if bool(model.flags.get("mine_scaled_back", false)):
					message = "The deadline passes, but the progress was enough to keep the company at the table — on worse terms. A scaled-back operation opens."
				else:
					message = "The mine reopens, but the town wobbled getting there. The company keeps a wary eye on the valley."
			"failure": message = "The company walks. What opens instead is a shoestring operation — enough to keep the mine committee alive, little more."
	var outcome_summary: Dictionary = {}
	if not model.is_active() and not model.last_outcome.is_empty():
		outcome_summary = {
			"outcome": String(model.last_outcome.get("outcome", model.status)),
			"trust_delta_applied": float(model.last_outcome.get("trust_delta", 0.0)),
			"stability_pass_count": int(eval.get("stability_pass_count", 0)),
			"stability_total": 3,
			"seats_gained": 0,
			"seats_required": 0,
			"mine_open": mine_open,
			"final_repair_progress": repair,
			"mine_ceiling": float(model.last_outcome.get("mine_ceiling", 0.0)),
		}
	var description: String = "Word spreads that the town held its charter review together, and Ridgeline Consolidated comes calling: they'll bankroll a full state-of-the-art reopening of the mine — if the legal gridlock is cleared before their window closes. Fund the legal effort, keep the town stable, and don't let them walk."
	if bool(model.flags.get("caretaker_restoration_failed", false)):
		description = "Even with the caretakers still in charge, Ridgeline Consolidated sees potential in the valley: they'll bankroll a full reopening of the mine — if the legal gridlock is cleared before their window closes. This is the town's chance to prove last year wrong."
	elif bool(model.flags.get("caretaker_restoration_partial", false)):
		description = "The charter review was messy, but Ridgeline Consolidated comes calling anyway: they'll bankroll a full reopening of the mine — if the legal gridlock is cleared before their window closes. Fund the legal effort, keep the town stable, and don't let them walk."
	return {
		"title": "Chapter 2: The Company's Deadline",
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
	var mine_open: bool = bool(snapshot.get("mine_open", false))
	var repair: float = float(snapshot.get("repair_progress", 0.0))
	var capacity: float = float(snapshot.get("mine_capacity", 0.0))
	var trust_v: float = float(snapshot.get("trust", 0.0))
	var fish: float = float(snapshot.get("fish_stock", 0.0))
	var trees: float = float(snapshot.get("forest_health", 0.0))
	var mine_local_seat: bool = bool(snapshot.get("mine_local_seat", false))
	var savings_nonneg: bool = bool(snapshot.get("all_savings_nonneg", false))
	var primary: Array = [
		{"id": "reopen_mine", "label": "Reopen the mine (clear legal gridlock)", "current": (100.0 if mine_open else repair), "target": 100.0, "status": ("complete" if mine_open else ("failed" if deadline_reached else "incomplete"))},
		{"id": "trust_min", "label": "Maintain town trust", "current": trust_v, "target": Thresholds.TRUST_SUCCESS_MIN, "status": model._obj_status(trust_v, Thresholds.TRUST_SUCCESS_MIN, Thresholds.WARN_TRUST, deadline_reached)},
		{"id": "fish_stock", "label": "Avoid fish stock collapse", "current": fish, "target": Thresholds.RESOURCE_MIN, "status": model._obj_status(fish, Thresholds.RESOURCE_MIN, Thresholds.WARN_RESOURCE, deadline_reached)},
		{"id": "forest_stock", "label": "Avoid forest collapse", "current": trees, "target": Thresholds.RESOURCE_MIN, "status": model._obj_status(trees, Thresholds.RESOURCE_MIN, Thresholds.WARN_RESOURCE, deadline_reached)},
	]
	var optional: Array = [
		{"id": "capacity_high", "label": "Open early and maintain capacity", "current": capacity, "target": CH2_CAPACITY_OPTIONAL, "status": ("complete" if (mine_open and capacity >= CH2_CAPACITY_OPTIONAL) else "incomplete")},
		{"id": "mine_local_seat", "label": "Seat a local on the mine committee", "current": (1.0 if mine_local_seat else 0.0), "target": 1.0, "status": ("complete" if mine_local_seat else "incomplete")},
		{"id": "savings_nonneg", "label": "Keep every sector out of debt", "current": (1.0 if savings_nonneg else 0.0), "target": 1.0, "status": ("complete" if savings_nonneg else "incomplete")},
		{"id": "strong_trust", "label": "End with strong public confidence", "current": trust_v, "target": Thresholds.STRONG_TRUST_OPTIONAL, "status": ("complete" if trust_v >= Thresholds.STRONG_TRUST_OPTIONAL else "incomplete")},
	]
	var stability_pass: int = 0
	if trust_v >= Thresholds.TRUST_SUCCESS_MIN: stability_pass += 1
	if fish >= Thresholds.RESOURCE_MIN: stability_pass += 1
	if trees >= Thresholds.RESOURCE_MIN: stability_pass += 1
	var all_primary: bool = mine_open and stability_pass == 3
	# Partial paths: reopened but a stability floor slipped, or not reopened with real legal progress.
	var would_partial: bool = (mine_open and stability_pass < 3) or (not mine_open and repair >= CH2_REPAIR_PARTIAL_MIN)
	return {
		"primary": primary,
		"optional": optional,
		"stability_pass_count": stability_pass,
		"all_primary_pass": all_primary,
		"would_success": all_primary,
		"would_partial": would_partial,
		"mine_open": mine_open,
		"repair_progress": repair,
	}


static func outcome(eval: Dictionary) -> Dictionary:
	var mine_open: bool = bool(eval.get("mine_open", false))
	if bool(eval.get("would_success", false)):
		return {"outcome": "success", "trust_delta": 5.0, "mine_ceiling": 0.0, "message": "The company signs. The mine reopens at full scale.", "flags": {"mine_corporate_backing": true}}
	if bool(eval.get("would_partial", false)):
		if mine_open:
			return {"outcome": "partial", "trust_delta": -2.0, "mine_ceiling": 0.0, "message": "The mine reopens, but the town wobbled getting there.", "flags": {"mine_reopened_shaky": true}}
		return {"outcome": "partial", "trust_delta": -2.0, "mine_ceiling": CH2_SCALED_CEILING, "message": "The company scales back to a smaller operation on worse terms.", "flags": {"mine_scaled_back": true}}
	return {"outcome": "failure", "trust_delta": -8.0, "mine_ceiling": CH2_SHOESTRING_CEILING, "message": "The company walks. A shoestring operation opens in its place.", "flags": {"mine_shoestring": true}}
