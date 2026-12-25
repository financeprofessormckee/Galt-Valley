class_name SectorTabsUI
extends RefCounted

var main: Control

const FARM_INVEST_UPGRADES: Array = ["soil_restore", "farm_fert", "farm_rec", "farm_expand_1", "farm_expand_2", "specialty_crop"]

const INVEST_TOOLTIPS: Dictionary = {
	"soil_restore": "Adds +20 soil fertility immediately.\nNo annual maintenance.",
	"farm_fert":    "Reduces annual fertilizer depletion. Max level 3.\n$2/yr maintenance per level.",
	"farm_rec":     "Increases annual natural soil recovery. Max level 3.\n$2/yr maintenance per level.",
	"fish_restock": "Adds +25 fish stock immediately.\nNo annual maintenance.",
	"fishery_hab":  "Improves fish habitat quality, boosting stock growth. Max level 3.\n$2/yr maintenance per level.",
	"fishery_enf":  "Strengthens enforcement, reducing harvest leakage. Max level 3.\n$2/yr maintenance per level.",
	"tree_replant": "Adds +100 tree stock immediately.\nNo annual maintenance.",
	"forest_fire":  "Reduces annual fire risk. Max level 3.\n$2/yr maintenance per level.",
	"forest_seed":  "Improves natural reseeding rate. Max level 3.\n$2/yr maintenance per level.",
	"mine_permit":  "Advances mine repair progress by +6.\nNo annual maintenance.",
	"mine_shore":   "Increases mine capacity by +20.\nNo annual maintenance.",
	"mine_tech":    "Improves extraction efficiency. Max level 3.\n$2/yr maintenance per level.",
	"mine_auto":    "Improves automation, reducing operating costs. Max level 3.\n$2/yr maintenance per level.",
	"nature_trails":     "Adds up to +5 Trust/yr scaled by nature health (fish+forest stocks).\nUpkeep: $1.0/yr. If unfunded: no bonus.",
	"town_square":       "Adds +10 Trust/yr flat.\nUpkeep: $2.0/yr. If unfunded: -5 Trust/yr penalty.",
	"municipal_records": "Boosts budget efficiency +20% (enforcement, maintenance, legal).\nUpkeep: $4.0/yr. If unfunded: no bonus.",
	"upgraded_roads":    "Boosts all sector gross income +10%.\nUpkeep: $7.5/yr. If unfunded: no bonus.",
	"fishery_gear":      "Sustainable fishing gear. Max level 3.\n+5% fishery income per level (cap +15%). Does not raise harvest intensity.\n$2/yr maintenance per level. Requires mine open.",
	"fishery_hatchery":  "Hatchery program. One-time.\nFish stock cannot drop below 100.\nRequires hotel open, Trust >= 70, and Fishery Rep Affection >= 60.",
	"forest_eff":        "Logging efficiency. Max level 3.\n+5% forest income per level (cap +15%). Does not raise logging intensity.\n$2/yr maintenance per level. Requires mine open.",
	"forest_lookout":    "Wildfire lookout. One-time.\nFire loss halved (50% -> 25% of tree stock).\nRequires hotel open.",
	"mine_safety":       "Safety infrastructure. Max level 3.\nDepreciation -0.5/yr per level (floor 2.5).\n$2/yr maintenance per level. Requires mine open and Trust >= 50.",
	"mine_expand":       "Expansion shaft. One-time.\nRaises base income from 150 to 180.\nRequires mine open, Trust >= 70, capacity >= 80, and Mine Rep Affection >= 60.",
	"visitor_centre":    "Visitor centre. One-time.\nRaises hotel base demand from 120 to 140.\nRequires hotel open.",
	"community_hall":    "Community hall. One-time.\n+3 satisfaction/yr to all three committees.\nRequires hotel open, Trust >= 60, and Mayor Affection >= 60.",
	"farm_expand_1":     "Additional parcel. One-time.\nRaises farm base yield from 100 to 140.\nRequires mine open and Trust >= 60. Funded from Farm Savings.",
	"farm_expand_2":     "Market gardens. One-time.\nRaises farm base yield from 140 to 180.\nRequires hotel open, Trust >= 70, and Additional Parcel already built.",
	"specialty_crop":    "Specialty crop trial. One-time.\nUnlocks a Wheat/Specialty mix slider on Farm.\nSpecialty pays up to 2.0x at soil>=60, 0.5x at soil<=30; depletion x1.6; winter yield x0.20.\nRequires Trust >= 50 and soil fertility >= 40.",
	"premium_fishery":   "Diversify catch. One-time.\nFishery committee begins mixing in a premium species.\nPremium pays 2.2x price but grows 50% slower and draws 50% more illegal harvest.\nRequires mine open, Trust >= 55, and Fish Stock >= 300.",
	"hardwood_program":  "Hardwood program. One-time.\nForest committee begins mixing in hardwood timber.\nHardwood pays up to 2.5x (requires Tree Stock >= 400), grows 60% slower, 25% more fire loss.\nRequires mine open, Trust >= 55, Tree Stock >= 400, and Forest Rep Affection >= 60.",
	"high_grade_ore":    "High-grade ore. One-time.\nMine committee begins pursuing high-grade ore.\nPremium gives 1.8x income per capacity point but depreciates 60% faster; full premium requires Capacity >= 70.\nRequires Trust >= 60 and Capacity >= 70.",
}

func setup(m: Control) -> void:
	main = m

func is_farm_invest(upgrade: String) -> bool:
	return FARM_INVEST_UPGRADES.has(upgrade)

func aff_suffix(affection: float) -> String:
	var pct: int = int(round(clampf(affection, 0.0, 100.0) / 100.0 * 20.0))
	return "  (Aff -" + str(pct) + "%)" if pct > 0 else ""

func upgrade_eff_aff(rep_key: String) -> float:
	# rep_key is a committee id ("fishery"/"forest"/"mine") under MVPv6's rewrite.
	if rep_key == "":
		return 0.0
	return main.composition.get_effective_affection(rep_key, main.npc)

func civic_aff() -> float:
	return main.composition.get_civic_effective_affection(main.npc)

func set_invest_btn(btn: Button, upgrade: String, label: String, t: float) -> void:
	var rep: String = main.savings.UPGRADE_REP.get(upgrade, "")
	var aff: float = upgrade_eff_aff(rep)
	var cost: float = main.savings.get_cost(main.savings.BASE_COSTS.get(upgrade, 0.0), t, aff)
	btn.text = label + "  $" + str(snapped(cost, 0.01)) + aff_suffix(aff)
	var non_farm: bool = not is_farm_invest(upgrade)
	var locked: bool = non_farm and (not main.action_economy.is_council_phase() or main._civic_locked())
	btn.disabled = locked or not main.savings.can_afford(upgrade, t, aff)
	btn.tooltip_text = INVEST_TOOLTIPS.get(upgrade, "")

func set_pw_btn(btn: Button, project: String, label: String, t: float) -> void:
	if main.public_works.is_built[project]:
		btn.text = label + "  [Built]"
		btn.disabled = true
	else:
		var civic_a: float = civic_aff()
		var cost: float = main.public_works.get_discounted_cost(project, t, civic_a)
		btn.text = label + "  $" + str(snapped(cost, 0.01)) + aff_suffix(civic_a)
		var total: float = main.surplus_allocation.reserve_fund + main.savings.farm_savings
		btn.disabled = total < cost or not main.action_economy.is_council_phase() or main._civic_locked()
	btn.tooltip_text = INVEST_TOOLTIPS.get(project, "")

func on_pw_invest_pressed(project: String) -> void:
	if main._civic_locked():
		return
	var civic_a: float = civic_aff()
	if project == "community_hall" and (main.trust.trust < 60.0 or civic_a < 60.0):
		return
	var result = main.public_works.purchase(project, main.surplus_allocation.reserve_fund, main.savings.farm_savings, main.trust.trust, civic_a)
	if result["success"]:
		main.chapter.record_event("public_work_purchased", {"project_id": project})
		main.surplus_allocation.reserve_fund -= result["town_deduction"]
		main.savings.farm_savings -= result["farm_deduction"]
		if project == "visitor_centre":
			main.hotel.base_demand = 140.0
		refresh_after_purchase()
		main.chapter_tab_ui.refresh_tab()
	update_investment_buttons()

func on_invest_pressed(upgrade_name: String) -> void:
	if main._civic_locked() and not is_farm_invest(upgrade_name):
		return
	# Enforce trust / capacity gates for tier-1 and tier-2 one-time projects
	var t: float = main.trust.trust
	match upgrade_name:
		"mine_safety":
			if t < 50.0: return
		"mine_expand":
			if t < 70.0 or main.mine.mine_capacity < 80.0 or upgrade_eff_aff("mine") < 60.0: return
		"fishery_hatchery":
			if t < 70.0 or upgrade_eff_aff("fishery") < 60.0: return
		"farm_expand_1":
			if t < 60.0: return
		"farm_expand_2":
			if t < 70.0 or not main.savings.farm_expanded_1: return
		"hotel_permit":
			if not main.mine.is_open or t < 60.0 or main.hotel.tourism_active: return
		"specialty_crop":
			if t < 50.0 or main.farm.soil_fertility < 40.0: return
		"premium_fishery":
			if not main.mine.is_open or t < 55.0 or main.fishery.fish_stock < 300.0: return
		"hardwood_program":
			if not main.mine.is_open or t < 55.0 or main.forest.tree_stock < 400.0 or upgrade_eff_aff("forest") < 60.0: return
		"high_grade_ore":
			if not main.mine.is_open or t < 60.0 or main.mine.mine_capacity < 70.0: return
	var rep: String = main.savings.UPGRADE_REP.get(upgrade_name, "")
	var aff: float = upgrade_eff_aff(rep)
	var result = main.savings.purchase(upgrade_name, main.trust.trust, aff)
	if result["success"]:
		main.chapter.record_event("investment_purchased", {"investment_id": upgrade_name})
		match upgrade_name:
			"soil_restore": main.farm.soil_fertility = minf(100.0, main.farm.soil_fertility + result["effect"])
			"fish_restock":  main.fishery.fish_stock = minf(main.fishery.carrying_capacity, main.fishery.fish_stock + result["effect"])
			"tree_replant":  main.forest.tree_stock  = minf(main.forest.carrying_capacity,  main.forest.tree_stock  + result["effect"])
			"mine_permit":
				main.mine.repair_progress = minf(100.0, main.mine.repair_progress + result["effect"])
				if main.mine.repair_progress >= 100.0:
					main.mine.is_open = true
					main.mine.mine_capacity = minf(100.0, main.mine.capacity_ceiling)
			"mine_shore": main.mine.mine_capacity = minf(main.mine.capacity_ceiling, main.mine.mine_capacity + result["effect"])
			"mine_expand": main.mine.base_income = 180.0
			"fishery_hatchery": main.fishery.stock_floor = 100.0
			"forest_lookout": main.forest.fire_damage_fraction = 0.25
			"farm_expand_1": main.farm.base_yield = 140.0
			"farm_expand_2": main.farm.base_yield = 180.0
			"hotel_permit":
				main.hotel.construction_progress = minf(100.0, main.hotel.construction_progress + result["effect"])
				if main.hotel.construction_progress >= 100.0:
					main.hotel.tourism_active = true
		refresh_after_purchase()
		main.chapter_tab_ui.refresh_tab()
	update_investment_buttons()

func set_debt_color(label: Label, value: float) -> void:
	if value < 0.0:
		label.add_theme_color_override("font_color", Color.RED)
	else:
		label.remove_theme_color_override("font_color")

func refresh_after_purchase() -> void:
	if main.background_manager != null:
		main.background_manager.refresh_for_state(0.35)
	var fs: float = snapped(main.savings.farm_savings, 0.01)
	main.farm_savings_label.text    = "Farm Savings: " + str(fs)
	set_debt_color(main.farm_savings_label, main.savings.farm_savings)
	main.fishery_savings_label.text = "Fishery Savings: " + str(snapped(main.savings.fishery_savings, 0.01)) + "  (Farm: " + str(fs) + ")"
	set_debt_color(main.fishery_savings_label, main.savings.fishery_savings)
	main.forest_savings_label.text  = "Forest Savings: " + str(snapped(main.savings.forest_savings, 0.01)) + "  (Farm: " + str(fs) + ")"
	set_debt_color(main.forest_savings_label, main.savings.forest_savings)
	main.mine_savings_label.text    = "Mine Savings: " + str(snapped(main.savings.mine_savings, 0.01)) + "  (Farm: " + str(fs) + ")"
	set_debt_color(main.mine_savings_label, main.savings.mine_savings)
	main.soil_label.text            = "Soil Fertility: " + str(snapped(main.farm.soil_fertility, 0.01))
	main.stock_label.text           = "Fish Stock: " + str(snapped(main.fishery.fish_stock, 0.01))
	main.tree_stock_label.text      = "Tree Stock: " + str(snapped(main.forest.tree_stock, 0.01))
	main.mine_repair_label.text     = "Repair Progress: " + str(snapped(main.mine.repair_progress, 0.01))
	main.mine_confidence_label.text = "Capacity: " + str(snapped(main.mine.mine_capacity, 0.01))
	main.mine_open_label.text       = "Mine Open: " + str(main.mine.is_open)
	main.reserve_fund_label.text    = "Reserve Fund: " + str(snapped(main.surplus_allocation.reserve_fund, 0.01))
	main.pw_reserve_label.text      = "Town Reserve Fund: " + str(snapped(main.surplus_allocation.reserve_fund, 0.01))
	main.hotel_savings_label.text   = "Hotel Savings: " + str(snapped(main.savings.hotel_savings, 0.01)) + "  (Farm: " + str(fs) + ")"
	set_debt_color(main.hotel_savings_label, main.savings.hotel_savings)
	if not main.hotel.tourism_active:
		main.tourism_progress_label.text = "Construction Progress: " + str(snapped(main.hotel.construction_progress, 0.1)) + " / 100  (requires Mine open + Trust >= 60; funded via Tourism Budget slider)"
	main.trust_label.text = "Trust: " + str(snapped(main.trust.trust, 0.1))
	patch_summary_soil()

func patch_summary_soil() -> void:
	var lines: PackedStringArray = main.summary_label.text.split("\n")
	for i in range(lines.size()):
		var line: String = String(lines[i])
		if line.begins_with("Farm      | Soil:"):
			var rest: String = ""
			var idx: int = line.find("  Yield:")
			if idx >= 0:
				rest = line.substr(idx)
			lines[i] = "Farm      | Soil: " + str(snapped(main.farm.soil_fertility, 0.01)) + rest
		elif line.begins_with("Fishery   | Stock:"):
			var rest_f: String = ""
			var idx_f: int = line.find("  Income:")
			if idx_f >= 0:
				rest_f = line.substr(idx_f)
			lines[i] = "Fishery   | Stock: " + str(snapped(main.fishery.fish_stock, 0.01)) + rest_f
		elif line.begins_with("Forest    | Trees:"):
			var rest_t: String = ""
			var idx_t: int = line.find("  Income:")
			if idx_t >= 0:
				rest_t = line.substr(idx_t)
			lines[i] = "Forest    | Trees: " + str(snapped(main.forest.tree_stock, 0.01)) + rest_t
		elif line.begins_with("Trust     |"):
			lines[i] = "Trust     | " + str(snapped(main.trust.trust, 0.01))
		elif line.begins_with("Debt      |"):
			lines[i] = (
				"Debt      | Farm: " + ("DEBT" if main.savings.farm_savings < 0.0 else "ok") +
				"  Fishery: " + ("DEBT" if main.savings.fishery_savings < 0.0 else "ok") +
				"  Forest: " + ("DEBT" if main.savings.forest_savings < 0.0 else "ok") +
				"  Mine: " + ("DEBT" if main.savings.mine_savings < 0.0 else "ok") +
				"  Town: " + ("DEBT" if main.surplus_allocation.reserve_fund < 0.0 else "ok")
			)
	main.summary_label.text = "\n".join(lines)

func update_investment_buttons() -> void:
	var t: float = main.trust.trust
	var savings = main.savings
	var mine = main.mine
	var hotel = main.hotel
	var npc = main.npc
	var farm = main.farm
	var fishery = main.fishery
	var forest = main.forest
	var public_works = main.public_works
	set_invest_btn(main.soil_restore_btn, "soil_restore", "Soil Restore +20", t)
	set_invest_btn(main.farm_fert_btn,    "farm_fert",    "Fert Reduction Lv" + str(savings.farm_fert_level) + "/3", t)
	set_invest_btn(main.farm_rec_btn,     "farm_rec",     "Nat Recovery Lv"   + str(savings.farm_rec_level)  + "/3", t)
	set_invest_btn(main.fish_restock_btn, "fish_restock", "Restock +25",  t)
	set_invest_btn(main.fishery_hab_btn,  "fishery_hab",  "Habitat Lv"    + str(savings.fishery_hab_level) + "/3", t)
	set_invest_btn(main.fishery_enf_btn,  "fishery_enf",  "Enf Mod Lv"    + str(savings.fishery_enf_level) + "/3", t)
	set_invest_btn(main.tree_replant_btn, "tree_replant", "Replant +100", t)
	set_invest_btn(main.forest_fire_btn,  "forest_fire",  "Fire Red Lv"   + str(savings.forest_fire_level) + "/3", t)
	set_invest_btn(main.forest_seed_btn,  "forest_seed",  "Reseeding Lv"  + str(savings.forest_seed_level) + "/3", t)
	set_invest_btn(main.mine_permit_btn,  "mine_permit",  "Expedite +6 Repair", t)
	set_invest_btn(main.mine_shore_btn,   "mine_shore",   "Shoring +20 Cap", t)
	set_invest_btn(main.mine_tech_btn,    "mine_tech",    "Extr Tech Lv"  + str(savings.mine_tech_level) + "/3", t)
	set_invest_btn(main.mine_auto_btn,    "mine_auto",    "Auto Sys Lv"   + str(savings.mine_auto_level) + "/3", t)
	set_invest_btn(main.mine_safety_btn,  "mine_safety",  "Safety Infra Lv" + str(savings.mine_safety_level) + "/3", t)
	set_invest_btn(main.mine_expand_btn,  "mine_expand",  "Expansion Shaft" + ("  [Built]" if savings.mine_expanded else ""), t)
	set_invest_btn(main.fishery_gear_btn, "fishery_gear", "Sust Gear Lv"  + str(savings.fishery_gear_level) + "/3", t)
	set_invest_btn(main.fishery_hatchery_btn, "fishery_hatchery", "Hatchery Program" + ("  [Built]" if savings.fishery_hatchery else ""), t)
	set_invest_btn(main.forest_eff_btn,   "forest_eff",   "Logging Eff Lv" + str(savings.forest_eff_level) + "/3", t)
	set_invest_btn(main.forest_lookout_btn, "forest_lookout", "Wildfire Lookout" + ("  [Built]" if savings.forest_lookout else ""), t)
	set_invest_btn(main.farm_expand_1_btn, "farm_expand_1", "Additional Parcel" + ("  [Built]" if savings.farm_expanded_1 else ""), t)
	set_invest_btn(main.farm_expand_2_btn, "farm_expand_2", "Market Gardens"    + ("  [Built]" if savings.farm_expanded_2 else ""), t)
	set_invest_btn(main.hotel_permit_btn, "hotel_permit", "Expedite +10 Construction", t)
	main.hotel_permit_btn.visible = mine.is_open and t >= 60.0 and not hotel.tourism_active
	# Mine button visibility: permit pre-open only; others post-open only
	main.mine_permit_btn.visible = not mine.is_open
	main.mine_shore_btn.visible  = mine.is_open
	main.mine_tech_btn.visible   = mine.is_open
	main.mine_auto_btn.visible   = mine.is_open
	# Tier 1 (mine reopen) buttons
	main.mine_safety_btn.visible = mine.is_open
	main.fishery_gear_btn.visible = mine.is_open
	main.forest_eff_btn.visible   = mine.is_open
	main.mine_expand_btn.visible  = mine.is_open
	# Additional trust / capacity gates on Tier 1
	if main.mine_safety_btn.visible and t < 50.0:
		main.mine_safety_btn.disabled = true
	if main.mine_expand_btn.visible and (t < 70.0 or mine.mine_capacity < 80.0 or savings.mine_expanded or npc.get_affection("mine_rep") < 60.0):
		main.mine_expand_btn.disabled = true
	# Tier 2 (hotel active) buttons
	main.fishery_hatchery_btn.visible = hotel.tourism_active
	main.forest_lookout_btn.visible   = hotel.tourism_active
	if main.fishery_hatchery_btn.visible and (t < 70.0 or savings.fishery_hatchery or npc.get_affection("fishery_rep") < 60.0):
		main.fishery_hatchery_btn.disabled = true
	if main.forest_lookout_btn.visible and savings.forest_lookout:
		main.forest_lookout_btn.disabled = true
	# Farm Expansion I (Tier 1, mine-gated, trust >= 60)
	main.farm_expand_1_btn.visible = mine.is_open
	if main.farm_expand_1_btn.visible and (t < 60.0 or savings.farm_expanded_1):
		main.farm_expand_1_btn.disabled = true
	# Farm Expansion II (Tier 2, hotel-gated, trust >= 70, requires Tier 1)
	main.farm_expand_2_btn.visible = hotel.tourism_active
	if main.farm_expand_2_btn.visible and (t < 70.0 or not savings.farm_expanded_1 or savings.farm_expanded_2):
		main.farm_expand_2_btn.disabled = true
	# Product Variety unlocks (MVPv3 #29)
	set_invest_btn(main.specialty_crop_btn,   "specialty_crop",   "Specialty Crop Trial"   + ("  [Built]" if savings.specialty_crop_unlocked else ""), t)
	set_invest_btn(main.premium_fishery_btn,  "premium_fishery",  "Diversify Catch"        + ("  [Built]" if savings.premium_fishery_unlocked else ""), t)
	set_invest_btn(main.hardwood_program_btn, "hardwood_program", "Hardwood Program"       + ("  [Built]" if savings.hardwood_program_unlocked else ""), t)
	set_invest_btn(main.high_grade_ore_btn,   "high_grade_ore",   "High-Grade Ore Program" + ("  [Built]" if savings.high_grade_ore_unlocked else ""), t)
	if main.specialty_crop_btn.visible and (t < 50.0 or farm.soil_fertility < 40.0 or savings.specialty_crop_unlocked):
		main.specialty_crop_btn.disabled = true
	main.premium_fishery_btn.visible = mine.is_open
	if main.premium_fishery_btn.visible and (t < 55.0 or fishery.fish_stock < 300.0 or savings.premium_fishery_unlocked):
		main.premium_fishery_btn.disabled = true
	main.hardwood_program_btn.visible = mine.is_open
	if main.hardwood_program_btn.visible and (t < 55.0 or forest.tree_stock < 400.0 or savings.hardwood_program_unlocked or npc.get_affection("forest_rep") < 60.0):
		main.hardwood_program_btn.disabled = true
	main.high_grade_ore_btn.visible = mine.is_open
	if main.high_grade_ore_btn.visible and (t < 60.0 or mine.mine_capacity < 70.0 or savings.high_grade_ore_unlocked):
		main.high_grade_ore_btn.disabled = true
	main.specialty_share_slider.visible = savings.specialty_crop_unlocked
	main.specialty_share_label.visible  = savings.specialty_crop_unlocked
	# Public Works buttons
	set_pw_btn(main.pw_nature_trails_btn,     "nature_trails",     "Nature Trails",      t)
	set_pw_btn(main.pw_town_square_btn,       "town_square",       "Town Square",        t)
	set_pw_btn(main.pw_municipal_records_btn, "municipal_records", "Municipal Records",  t)
	set_pw_btn(main.pw_upgraded_roads_btn,    "upgraded_roads",    "Upgraded Roads",     t)
	set_pw_btn(main.pw_visitor_centre_btn,    "visitor_centre",    "Visitor Centre",     t)
	set_pw_btn(main.pw_community_hall_btn,    "community_hall",    "Community Hall",     t)
	main.pw_visitor_centre_btn.visible = hotel.tourism_active
	main.pw_community_hall_btn.visible = hotel.tourism_active
	if main.pw_community_hall_btn.visible and not public_works.is_built["community_hall"] and (t < 60.0 or npc.get_affection("mayor") < 60.0):
		main.pw_community_hall_btn.disabled = true

func update_display(fish_result, farm_result, budget_result, forest_result, mine_result, trust_result, sat_result, sav_result, hotel_result) -> void:
	main.year_label.text = main.SEASONS[main.season] + " Year " + str(main.year)

	main.summary_label.text = (
		"Fishery   | Stock: " + str(snapped(fish_result["fish_stock"], .01)) +
		"  Income: " + str(snapped(fish_result["income"], .01)) +
		"  Collapse: " + str(fish_result["collapse"]) + "\n" +
		"Farm      | Soil: " + str(snapped(farm_result["soil_fertility"], .01)) +
		"  Yield: " + str(snapped(farm_result["yield"], .01)) +
		"  Income: " + str(snapped(farm_result["income"], .01)) + "\n" +
		"Forest    | Trees: " + str(snapped(forest_result["tree_stock"], .01)) +
		"  Income: " + str(snapped(forest_result["income"], .01)) +
		"  Fire: " + str(forest_result["fire_event"]) + "\n" +
		"Budget    | Revenue: " + str(snapped(budget_result["tax_revenue"], .01)) +
		"  Surplus: " + str(snapped(budget_result["surplus"], .01)) + "\n" +
		"Mine      | Open: " + str(mine_result["is_open"]) +
		"  Income: " + str(snapped(mine_result["income"], .01)) + "\n" +
		"Trust     | " + str(snapped(trust_result["trust"], .01)) + "\n" +
		"Satisfact | Fish: " + str(snapped(sat_result["fish_satisfaction"], .01)) +
		"  Forest: " + str(snapped(sat_result["forest_satisfaction"], .01)) +
		"  Mine: " + str(snapped(sat_result["mine_satisfaction"], .01)) + "\n" +
		"Tourism  | " + ("Active" if hotel_result["tourism_active"] else "Inactive") +
		"  Income: " + str(snapped(hotel_result["tourism_income"], .01)) + "\n" +
		"Debt      | Farm: " + ("DEBT" if sav_result["farm_savings"] < 0.0 else "ok") +
		"  Fishery: " + ("DEBT" if sav_result["fishery_savings"] < 0.0 else "ok") +
		"  Forest: " + ("DEBT" if sav_result["forest_savings"] < 0.0 else "ok") +
		"  Mine: " + ("DEBT" if sav_result["mine_savings"] < 0.0 else "ok") +
		"  Town: " + ("DEBT" if budget_result["reserve_fund"] < 0.0 else "ok")
	)

	main.stock_label.text = "Fish Stock: " + str(snapped(fish_result["fish_stock"], .01))
	main.harvest_label.text = "Total Harvest: " + str(snapped(fish_result["total_harvest"], .01))
	main.income_label.text = "Gross Income: " + str(snapped(fish_result["income"], .01))
	main.collapse_label.text = "Collapse: " + str(fish_result["collapse"])
	main.harvest_intensity_label.text = "Committee Harvest Intensity: " + str(snapped(fish_result["harvest_intensity"] * 100.0, 0.1)) + "%"
	if main.fish_breakdown_label != null:
		main.fish_breakdown_label.text = UiFormat.fmt_breakdown(fish_result.get("breakdown", {}))
	main.fishery_savings_label.text = "Fishery Savings: " + str(snapped(sav_result["fishery_savings"], 0.01)) + "  (Farm: " + str(snapped(sav_result["farm_savings"], 0.01)) + ")  | Graft -" + str(snapped(sav_result.get("fishery_leak", 0.0), 0.01))
	set_debt_color(main.fishery_savings_label, sav_result["fishery_savings"])
	main.fishery_maint_label.text = "Fishery Maintenance: " + str(snapped(sav_result["fishery_maintenance"], 0.01)) + "/yr"
	var fish_prem: float = fish_result.get("premium_share", 0.0)
	if main.savings.premium_fishery_unlocked:
		main.fishery_mix_label.text = "Product Mix: Common " + str(snapped((1.0 - fish_prem) * 100.0, 0.1)) + "% / Premium " + str(snapped(fish_prem * 100.0, 0.1)) + "%  (committee-set)"
	else:
		main.fishery_mix_label.text = "Product Mix: Common 100%  (Diversify Catch not unlocked)"

	main.soil_label.text = "Soil Fertility: " + str(snapped(farm_result["soil_fertility"], .01))
	main.farmyield_label.text = "Farm Yield: " + str(snapped(farm_result["yield"], .01))
	main.farmincome_label.text = "Gross Income: " + str(snapped(farm_result["income"], .01))
	main.farm_savings_label.text = "Farm Savings: " + str(snapped(sav_result["farm_savings"], 0.01))
	set_debt_color(main.farm_savings_label, sav_result["farm_savings"])
	main.farm_maint_label.text = "Farm Maintenance: " + str(snapped(sav_result["farm_maintenance"], 0.01)) + "/yr"
	var fs_pct: float = farm_result.get("specialty_share", 0.0) * 100.0
	if main.savings.specialty_crop_unlocked:
		main.farm_mix_label.text = "Product Mix: Wheat " + str(snapped(100.0 - fs_pct, 0.1)) + "% / Specialty " + str(snapped(fs_pct, 0.1)) + "%  (player-set)"
	else:
		main.farm_mix_label.text = "Product Mix: Wheat 100%  (Specialty Crop Trial not unlocked)"

	main.tax_rate_label.text = "Effective Tax Rate: " + str(snapped(budget_result["tax_rate"] * 100.0, 0.1)) + "%  (Trust-driven)"
	main.tax_revenue_label.text = "Tax Revenue: " + str(snapped(budget_result["tax_revenue"], 0.01))
	main.enf_budget_label.text = "Enforcement Budget: " + str(snapped(budget_result["enforcement_budget"], 0.01))
	main.maint_budget_label.text = "Maintenance Budget: " + str(snapped(budget_result["maintenance_budget"], 0.01))
	var tourism_phase_now: bool = main._tourism_phase_active()
	main.legal_budget_label.visible = (not mine_result["is_open"]) or tourism_phase_now
	var lb_prefix: String = "Tourism Budget: " if tourism_phase_now else "Legal Budget: "
	main.legal_budget_label.text = lb_prefix + str(snapped(budget_result["legal_budget"], 0.01))
	main.surplus_label.text = "Surplus: " + str(snapped(budget_result["surplus"], 0.01))
	main.reserve_fund_label.text = "Reserve Fund: " + str(snapped(budget_result["reserve_fund"], 0.01))
	set_debt_color(main.reserve_fund_label, budget_result["reserve_fund"])
	var pw_req: float = budget_result["pw_required"]
	main.pw_maint_required_label.text = "Maintenance Committee Required: " + str(snapped(pw_req, 0.01)) + " / yr"
	main.pw_status_label.text = ("Status: Funded" if budget_result["pw_is_funded"] else "Status: UNDERFUNDED") if pw_req > 0.0 else "Status: No projects built"
	main.pw_reserve_label.text = "Town Reserve Fund: " + str(snapped(budget_result["reserve_fund"], 0.01))
	set_debt_color(main.pw_reserve_label, budget_result["reserve_fund"])
	main.pw_required_tab_label.text = "Required Upkeep: " + str(snapped(pw_req, 0.01)) + " / yr"

	main.tree_stock_label.text = "Tree Stock: " + str(snapped(forest_result["tree_stock"], 0.01))
	main.forest_harvest_label.text = "Forest Harvest: " + str(snapped(forest_result["harvest"], 0.01))
	main.fire_event_label.text = "Fire: " + str(forest_result["fire_event"])
	main.forest_income_label.text = "Gross Income: " + str(snapped(forest_result["income"], 0.01))
	main.logging_intensity_label.text = "Committee Logging Intensity: " + str(snapped(forest_result["logging_intensity"] * 100.0, 0.1)) + "%"
	if main.forest_breakdown_label != null:
		main.forest_breakdown_label.text = UiFormat.fmt_breakdown(forest_result.get("breakdown", {}))
	main.forest_savings_label.text = "Forest Savings: " + str(snapped(sav_result["forest_savings"], 0.01)) + "  (Farm: " + str(snapped(sav_result["farm_savings"], 0.01)) + ")  | Graft -" + str(snapped(sav_result.get("forest_leak", 0.0), 0.01))
	set_debt_color(main.forest_savings_label, sav_result["forest_savings"])
	main.forest_maint_label.text = "Forest Maintenance: " + str(snapped(sav_result["forest_maintenance"], 0.01)) + "/yr"
	var forest_prem: float = forest_result.get("premium_share", 0.0)
	if main.savings.hardwood_program_unlocked:
		main.forest_mix_label.text = "Product Mix: Pulpwood " + str(snapped((1.0 - forest_prem) * 100.0, 0.1)) + "% / Hardwood " + str(snapped(forest_prem * 100.0, 0.1)) + "%  (committee-set)"
	else:
		main.forest_mix_label.text = "Product Mix: Pulpwood 100%  (Hardwood Program not unlocked)"

	main.mine_confidence_label.text = "Capacity: " + str(snapped(mine_result["mine_capacity"], 0.01))
	main.mine_repair_label.text = "Repair Progress: " + str(snapped(mine_result["repair_progress"], 0.01))
	main.mine_open_label.text = "Mine Open: " + str(mine_result["is_open"])
	main.mine_income_label.text = "Gross Income: " + str(snapped(mine_result["income"], 0.01))
	main.mine_savings_label.text = "Mine Savings: " + str(snapped(sav_result["mine_savings"], 0.01)) + "  (Farm: " + str(snapped(sav_result["farm_savings"], 0.01)) + ")  | Graft -" + str(snapped(sav_result.get("mine_leak", 0.0), 0.01))
	set_debt_color(main.mine_savings_label, sav_result["mine_savings"])
	main.mine_maint_label.text = "Mine Maintenance: " + str(snapped(sav_result["mine_maintenance"], 0.01)) + "/yr"
	var mine_prem: float = mine_result.get("premium_share", 0.0)
	if main.savings.high_grade_ore_unlocked and mine_result["is_open"]:
		main.mine_mix_label.text = "Product Mix: Base Ore " + str(snapped((1.0 - mine_prem) * 100.0, 0.1)) + "% / High-Grade " + str(snapped(mine_prem * 100.0, 0.1)) + "%  (committee-set)"
	else:
		main.mine_mix_label.text = "Product Mix: Base Ore 100%  (High-Grade Ore not unlocked)"

	main.trust_label.text = (
		"Trust: " + str(snapped(trust_result["trust"], 0.1)) +
		"  (Δ " + UiFormat.fmt_delta(trust_result["trust"] - main.prev_trust) + " this season)\n" +
		"  Surplus " + UiFormat.fmt_delta(trust_result["surplus_delta"]) +
		" | Collapse " + UiFormat.fmt_delta(trust_result["collapse_delta"]) +
		" | Fire " + UiFormat.fmt_delta(trust_result["fire_delta"]) +
		" | Fish " + UiFormat.fmt_delta(trust_result["fish_low_delta"]) +
		" | Forest " + UiFormat.fmt_delta(trust_result["forest_low_delta"]) +
		" | Ecology " + UiFormat.fmt_delta(trust_result["ecology_delta"]) +
		" | Works " + UiFormat.fmt_delta(trust_result["works_delta"]) +
		" | Debt " + UiFormat.fmt_delta(trust_result["debt_delta"])
	)

	main.fish_sat_label.text = (
		"Fishery Sat: " + str(snapped(sat_result["fish_satisfaction"], 0.1)) +
		"  (Δ " + UiFormat.fmt_delta(sat_result["fish_satisfaction"] - main.prev_fish_sat) + ")\n" +
		"  Income " + UiFormat.fmt_delta(sat_result["fish_bd"]["income"]) +
		" | Shock " + UiFormat.fmt_delta(sat_result["fish_bd"]["shock"]) +
		" | Sustain " + UiFormat.fmt_delta(sat_result["fish_bd"]["sustain"]) +
		" | Trust " + UiFormat.fmt_delta(sat_result["fish_bd"]["trust"]) +
		" | Revert " + UiFormat.fmt_delta(sat_result["fish_bd"]["reversion"]) +
		" | Debt " + UiFormat.fmt_delta(sat_result["fish_debt"])
	)
	main.forest_sat_label.text = (
		"Forest Sat: " + str(snapped(sat_result["forest_satisfaction"], 0.1)) +
		"  (Δ " + UiFormat.fmt_delta(sat_result["forest_satisfaction"] - main.prev_forest_sat) + ")\n" +
		"  Income " + UiFormat.fmt_delta(sat_result["forest_bd"]["income"]) +
		" | Shock " + UiFormat.fmt_delta(sat_result["forest_bd"]["shock"]) +
		" | Sustain " + UiFormat.fmt_delta(sat_result["forest_bd"]["sustain"]) +
		" | Trust " + UiFormat.fmt_delta(sat_result["forest_bd"]["trust"]) +
		" | Revert " + UiFormat.fmt_delta(sat_result["forest_bd"]["reversion"]) +
		" | Debt " + UiFormat.fmt_delta(sat_result["forest_debt"])
	)
	main.mine_sat_label.text = (
		"Mine Sat: " + str(snapped(sat_result["mine_satisfaction"], 0.1)) +
		"  (Δ " + UiFormat.fmt_delta(sat_result["mine_satisfaction"] - main.prev_mine_sat) + ")\n" +
		"  Income " + UiFormat.fmt_delta(sat_result["mine_bd"]["income"]) +
		" | Cap/Shock " + UiFormat.fmt_delta(sat_result["mine_bd"]["shock"]) +
		" | Trust " + UiFormat.fmt_delta(sat_result["mine_bd"]["trust"]) +
		" | Revert " + UiFormat.fmt_delta(sat_result["mine_bd"]["reversion"]) +
		" | Debt " + UiFormat.fmt_delta(sat_result["mine_debt"])
	)

	main.tourism_active_label.text = "Tourism Active: " + str(hotel_result["tourism_active"])
	main.tourism_income_label.text = "Gross Income: " + str(snapped(hotel_result["tourism_income"], 0.01))
	main.hotel_savings_label.text = "Hotel Savings: " + str(snapped(sav_result.get("hotel_savings", main.savings.hotel_savings), 0.01)) + "  (Farm: " + str(snapped(sav_result["farm_savings"], 0.01)) + ")"
	set_debt_color(main.hotel_savings_label, main.savings.hotel_savings)
	var cp: float = hotel_result.get("construction_progress", 0.0)
	if hotel_result["tourism_active"]:
		main.tourism_progress_label.text = "Construction: complete"
	else:
		main.tourism_progress_label.text = "Construction Progress: " + str(snapped(cp, 0.1)) + " / 100  (requires Mine open + Trust >= 60; funded via Tourism Budget slider)"

	update_investment_buttons()
	main.budget_tab_ui.update_slider_labels()
	update_events_display()

func update_events_display() -> void:
	var header: String = main.SEASONS[main.season] + " Year " + str(main.year) + " — "
	if main.last_event.get("active", false):
		main.event_current_label.text = header + main.last_event["name"] + ": " + main.last_event["flavor"]
	else:
		main.event_current_label.text = header + "Calm Season."
	var lines: PackedStringArray = []
	var hist: Array = main.random_events.history if main.random_events != null else []
	for i in range(hist.size() - 1, -1, -1):
		var h: Dictionary = hist[i]
		lines.append(main.SEASONS[int(h["season"])] + " Y" + str(h["year"]) + " — " + String(h["name"]) + ": " + String(h["flavor"]))
	main.event_history_label.text = "\n".join(lines)
