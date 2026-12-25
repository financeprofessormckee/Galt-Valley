class_name CommitteeTraitModel
extends RefCounted

# All eight effect keys; any trait omits keys it doesn't use, defaulted to 0.0 in get_effects().
const EFFECT_KEYS: Array = [
	"extraction_bias_pp",
	"resource_stress_restraint_pp",
	"income_pressure_response_pp",
	"worker_pressure_response_pp",
	"trust_restraint_pp",
	"trust_delta_per_season",
	"mine_confidence_threshold_delta",
	"mine_risk_delta_pp",
]

const TRAITS: Dictionary = {
	"distant_caretaker": {
		"display_name": "Distant Caretaker",
		"description": "Externally appointed and weakly tied to local long-term outcomes.",
		"effects": {
			"extraction_bias_pp": 3.0,
			"resource_stress_restraint_pp": 1.0,
			"income_pressure_response_pp": 5.0,
			"trust_restraint_pp": 0.0,
		},
	},
	"mandate_fulfiller": {
		"display_name": "Mandate Fulfiller",
		"description": "Prioritizes official production targets.",
		"effects": {
			"extraction_bias_pp": 4.0,
			"income_pressure_response_pp": 3.0,
		},
	},
	"local_steward": {
		"display_name": "Local Steward",
		"description": "Reduces extraction when local resources are under stress.",
		"effects": {
			"extraction_bias_pp": -1.0,
			"resource_stress_restraint_pp": 12.0,
			"trust_restraint_pp": 4.0,
			"trust_delta_per_season": 0.2,
		},
	},
	"working_families_advocate": {
		"display_name": "Working Families Advocate",
		"description": "Pushes committees to protect jobs and sector income.",
		"effects": {
			"worker_pressure_response_pp": 8.0,
			"income_pressure_response_pp": 3.0,
			"resource_stress_restraint_pp": 3.0,
		},
	},
	"growth_booster": {
		"display_name": "Growth Booster",
		"description": "Raises short-term production, but can strain trust and resources.",
		"effects": {
			"extraction_bias_pp": 7.0,
			"income_pressure_response_pp": 4.0,
			"trust_delta_per_season": -0.1,
		},
	},
	"technocrat": {
		"display_name": "Technocrat",
		"description": "Pushes policy toward sustainable target levels and reduces extremes.",
		"effects": {
			"resource_stress_restraint_pp": 7.0,
			"trust_restraint_pp": 2.0,
		},
	},
	"community_organizer": {
		"display_name": "Community Organizer",
		"description": "Improves local accountability and public trust.",
		"effects": {
			"trust_delta_per_season": 0.5,
			"trust_restraint_pp": 3.0,
			"resource_stress_restraint_pp": 4.0,
		},
	},
}


func get_trait(trait_id: String) -> Dictionary:
	return TRAITS.get(trait_id, {})


func get_effects(trait_id: String) -> Dictionary:
	var out: Dictionary = {}
	for key in EFFECT_KEYS:
		out[key] = 0.0
	if TRAITS.has(trait_id):
		for key in TRAITS[trait_id].get("effects", {}):
			out[key] = float(TRAITS[trait_id]["effects"][key])
	return out


func get_display(trait_id: String) -> Dictionary:
	var t: Dictionary = TRAITS.get(trait_id, {})
	return {
		"display_name": t.get("display_name", trait_id),
		"description": t.get("description", ""),
	}


func list_all() -> Array:
	return TRAITS.keys()
