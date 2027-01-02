extends Control

const BackgroundManagerScript = preload("res://scripts/ui/BackgroundManager.gd")
const DialogueUIScript = preload("res://scripts/ui/DialogueUI.gd")
const MusicManagerScript = preload("res://scripts/ui/MusicManager.gd")

var fishery
var farm
var town_budget
var forest
var mine
var trust
var governance
var satisfaction
var political_weight
var surplus_allocation
var savings
var public_works
var debt
var hotel
var random_events
var market
var market_label: Label
var action_economy
var npc
var committee_traits
var composition
var chapter
var budget_tab_ui: BudgetTabUI
var committees_tab_ui: CommitteesTabUI
var chapter_tab_ui: ChapterTabUI
var npc_tab_ui: NpcTabUI
var action_panel_ui: ActionPanelUI
var sector_tabs_ui: SectorTabsUI
var background_manager
var dialogue_ui
var music_manager
var chapter_flags: Dictionary = {}
var _pending_chapter_start: String = ""
# Chapter 4 "The Town Charter" permanent outcome lever (1.0 = no effect; >1 success bonus,
# <1 charter-revoked austerity). Scales the tax base in realize_season(). Top-level state
# (TownBudgetModel stays stateless), round-tripped in _serialize_game/_deserialize_game.
var charter_income_multiplier: float = 1.0
var last_event: Dictionary = {"active": false, "name": "", "flavor": ""}
var prev_total_income: float = 0.0
var prev_fish_income: float = 0.0
var prev_forest_income: float = 0.0
var prev_mine_income: float = 0.0
var prev_farm_income: float = 0.0
var prev_illegal_harvest: float = 0.0
var prev_fire_event: bool = false
var year: int = 1
var season: int = 0  # 0=Spring 1=Summer 2=Fall 3=Winter
const SEASONS := ["Spring", "Summer", "Fall", "Winter"]
var prev_trust: float = 0.0
var prev_fish_sat: float = 0.0
var prev_forest_sat: float = 0.0
var prev_mine_sat: float = 0.0
# Council timing v2: prev_*_budget feeds production with 1-season lag; pending stashes data between realize and apply.
var prev_enf_budget: float = 0.0
var prev_maint_budget: float = 0.0
var prev_legal_budget: float = 0.0
var prev_eff: float = 1.0
var prev_im: float = 1.0
var pending: Dictionary = {}

# Save/Load v1 — single slot, season-boundary only. See SaveGameService.gd.
var save_btn: Button
var load_btn: Button
var save_status_label: Label

@onready var year_label = $VBoxContainer/HBoxContainer/YearLabel
@onready var end_season_btn = $VBoxContainer/HBoxContainer/Button
@onready var current_slot_label = $VBoxContainer/ActionPanel/CurrentSlotLabel
@onready var slot_progress_label = $VBoxContainer/ActionPanel/SlotProgressLabel
@onready var work_on_farm_btn = $VBoxContainer/ActionPanel/ButtonGrid/WorkOnFarmBtn
@onready var extract_forest_btn = $VBoxContainer/ActionPanel/ButtonGrid/ExtractForestBtn
@onready var extract_fishery_btn = $VBoxContainer/ActionPanel/ButtonGrid/ExtractFisheryBtn
@onready var extract_mine_btn = $VBoxContainer/ActionPanel/ButtonGrid/ExtractMineBtn
@onready var visit_town_btn = $VBoxContainer/ActionPanel/ButtonGrid/VisitTownBtn
@onready var visit_hotel_btn = $VBoxContainer/ActionPanel/ButtonGrid/VisitHotelBtn
@onready var visit_mayor_btn = $VBoxContainer/ActionPanel/ButtonGrid/VisitMayorBtn
@onready var visit_forest_rep_btn = $VBoxContainer/ActionPanel/ButtonGrid/VisitForestRepBtn
@onready var visit_fishery_rep_btn = $VBoxContainer/ActionPanel/ButtonGrid/VisitFisheryRepBtn
@onready var visit_mine_rep_btn = $VBoxContainer/ActionPanel/ButtonGrid/VisitMineRepBtn
@onready var week_label_1 = $VBoxContainer/ActionPanel/CalendarGrid/Week1Label
@onready var week_label_2 = $VBoxContainer/ActionPanel/CalendarGrid/Week2Label
@onready var week_label_3 = $VBoxContainer/ActionPanel/CalendarGrid/Week3Label
@onready var week_label_4 = $VBoxContainer/ActionPanel/CalendarGrid/Week4Label
@onready var summary_label = $VBoxContainer/TabContainer/Summary/SummaryLabel

@onready var stock_label = $VBoxContainer/TabContainer/Fishery/StockLabel
@onready var harvest_label = $VBoxContainer/TabContainer/Fishery/HarvestLabel
@onready var income_label = $VBoxContainer/TabContainer/Fishery/IncomeLabel
@onready var collapse_label = $VBoxContainer/TabContainer/Fishery/CollapseLabel
@onready var harvest_intensity_label = $VBoxContainer/TabContainer/Fishery/HarvestIntensityLabel
@onready var fishery_savings_label = $VBoxContainer/TabContainer/Fishery/FisherySavingsLabel
@onready var fishery_maint_label = $VBoxContainer/TabContainer/Fishery/FisheryMaintenanceLabel
@onready var fish_restock_btn = $VBoxContainer/TabContainer/Fishery/FishRestockBtn
@onready var fishery_hab_btn = $VBoxContainer/TabContainer/Fishery/FisheryHabBtn
@onready var fishery_enf_btn = $VBoxContainer/TabContainer/Fishery/FisheryEnfBtn
@onready var fishery_gear_btn = $VBoxContainer/TabContainer/Fishery/FisheryGearBtn
@onready var fishery_hatchery_btn = $VBoxContainer/TabContainer/Fishery/FisheryHatcheryBtn
@onready var premium_fishery_btn = $VBoxContainer/TabContainer/Fishery/PremiumFisheryBtn
@onready var fishery_mix_label = $VBoxContainer/TabContainer/Fishery/FisheryMixLabel

@onready var soil_label = $VBoxContainer/TabContainer/Farm/SoilLabel
@onready var farmyield_label = $VBoxContainer/TabContainer/Farm/FarmYieldLabel
@onready var farmincome_label = $VBoxContainer/TabContainer/Farm/FarmIncomeLabel
@onready var cropintensity_label = $VBoxContainer/TabContainer/Farm/CropIntensityLabel
@onready var fertilizer_label = $VBoxContainer/TabContainer/Farm/FertilizerLabel
@onready var cropintensity_slider = $VBoxContainer/TabContainer/Farm/CropIntensitySlider
@onready var fertilizer_slider = $VBoxContainer/TabContainer/Farm/FertilizerSlider
@onready var farm_savings_label = $VBoxContainer/TabContainer/Farm/FarmSavingsLabel
@onready var farm_maint_label = $VBoxContainer/TabContainer/Farm/FarmMaintenanceLabel
@onready var soil_restore_btn = $VBoxContainer/TabContainer/Farm/SoilRestoreBtn
@onready var farm_fert_btn = $VBoxContainer/TabContainer/Farm/FarmFertBtn
@onready var farm_rec_btn = $VBoxContainer/TabContainer/Farm/FarmRecBtn
@onready var farm_expand_1_btn = $VBoxContainer/TabContainer/Farm/FarmExpand1Btn
@onready var farm_expand_2_btn = $VBoxContainer/TabContainer/Farm/FarmExpand2Btn
@onready var specialty_crop_btn = $VBoxContainer/TabContainer/Farm/SpecialtyCropBtn
@onready var specialty_share_label = $VBoxContainer/TabContainer/Farm/SpecialtyShareLabel
@onready var specialty_share_slider = $VBoxContainer/TabContainer/Farm/SpecialtyShareSlider
@onready var farm_mix_label = $VBoxContainer/TabContainer/Farm/FarmMixLabel

@onready var tree_stock_label = $VBoxContainer/TabContainer/Forest/TreeStockLabel
@onready var forest_harvest_label = $VBoxContainer/TabContainer/Forest/ForestHarvestLabel
@onready var fire_event_label = $VBoxContainer/TabContainer/Forest/FireEventLabel
@onready var forest_income_label = $VBoxContainer/TabContainer/Forest/ForestIncomeLabel
@onready var logging_intensity_label = $VBoxContainer/TabContainer/Forest/LoggingIntensityLabel
@onready var forest_savings_label = $VBoxContainer/TabContainer/Forest/ForestSavingsLabel
@onready var forest_maint_label = $VBoxContainer/TabContainer/Forest/ForestMaintenanceLabel
@onready var tree_replant_btn = $VBoxContainer/TabContainer/Forest/TreeReplantBtn
@onready var forest_fire_btn = $VBoxContainer/TabContainer/Forest/ForestFireBtn
@onready var forest_seed_btn = $VBoxContainer/TabContainer/Forest/ForestSeedBtn
@onready var forest_eff_btn = $VBoxContainer/TabContainer/Forest/ForestEffBtn
@onready var forest_lookout_btn = $VBoxContainer/TabContainer/Forest/ForestLookoutBtn
@onready var hardwood_program_btn = $VBoxContainer/TabContainer/Forest/HardwoodProgramBtn
@onready var forest_mix_label = $VBoxContainer/TabContainer/Forest/ForestMixLabel

@onready var tax_revenue_label = $VBoxContainer/TabContainer/TownBudget/TaxRevenueLabel
@onready var enf_budget_label = $VBoxContainer/TabContainer/TownBudget/EnfBudgetLabel
@onready var maint_budget_label = $VBoxContainer/TabContainer/TownBudget/MaintBudgetLabel
@onready var legal_budget_label = $VBoxContainer/TabContainer/TownBudget/LegalBudgetLabel
@onready var surplus_label = $VBoxContainer/TabContainer/TownBudget/SurplusLabel
@onready var enf_share_label    = $VBoxContainer/TabContainer/TownBudget/EnfShareLabel
@onready var enf_share_slider   = $VBoxContainer/TabContainer/TownBudget/EnfShareSlider
@onready var maint_share_label  = $VBoxContainer/TabContainer/TownBudget/MaintShareLabel
@onready var maint_share_slider = $VBoxContainer/TabContainer/TownBudget/MaintShareSlider
@onready var legal_share_label  = $VBoxContainer/TabContainer/TownBudget/LegalShareLabel
@onready var legal_share_slider = $VBoxContainer/TabContainer/TownBudget/LegalShareSlider
@onready var reserve_share_label  = $VBoxContainer/TabContainer/TownBudget/ReserveShareLabel
@onready var reserve_share_slider = $VBoxContainer/TabContainer/TownBudget/ReserveShareSlider
@onready var reserve_fund_label   = $VBoxContainer/TabContainer/TownBudget/ReserveFundLabel
@onready var tax_rate_label = $VBoxContainer/TabContainer/TownBudget/TaxRateLabel

@onready var mine_confidence_label = $VBoxContainer/TabContainer/Mine/MineConfidenceLabel
@onready var mine_repair_label = $VBoxContainer/TabContainer/Mine/MineRepairLabel
@onready var mine_open_label = $VBoxContainer/TabContainer/Mine/MineOpenLabel
@onready var mine_income_label = $VBoxContainer/TabContainer/Mine/MineIncomeLabel
@onready var mine_savings_label = $VBoxContainer/TabContainer/Mine/MineSavingsLabel
@onready var mine_maint_label = $VBoxContainer/TabContainer/Mine/MineMaintenanceLabel
@onready var mine_permit_btn = $VBoxContainer/TabContainer/Mine/MinePermitBtn
@onready var mine_shore_btn = $VBoxContainer/TabContainer/Mine/MineShoreBtn
@onready var mine_tech_btn = $VBoxContainer/TabContainer/Mine/MineTechBtn
@onready var mine_auto_btn = $VBoxContainer/TabContainer/Mine/MineAutoBtn
@onready var mine_safety_btn = $VBoxContainer/TabContainer/Mine/MineSafetyBtn
@onready var mine_expand_btn = $VBoxContainer/TabContainer/Mine/MineExpandBtn
@onready var high_grade_ore_btn = $VBoxContainer/TabContainer/Mine/HighGradeOreBtn
@onready var mine_mix_label = $VBoxContainer/TabContainer/Mine/MineMixLabel

@onready var pw_nature_trails_btn     = $VBoxContainer/TabContainer/PublicWorks/PWNatureTrailsBtn
@onready var pw_town_square_btn       = $VBoxContainer/TabContainer/PublicWorks/PWTownSquareBtn
@onready var pw_municipal_records_btn = $VBoxContainer/TabContainer/PublicWorks/PWMunicipalRecordsBtn
@onready var pw_upgraded_roads_btn    = $VBoxContainer/TabContainer/PublicWorks/PWUpgradedRoadsBtn
@onready var pw_visitor_centre_btn    = $VBoxContainer/TabContainer/PublicWorks/PWVisitorCentreBtn
@onready var pw_community_hall_btn    = $VBoxContainer/TabContainer/PublicWorks/PWCommunityHallBtn
@onready var pw_reserve_label         = $VBoxContainer/TabContainer/PublicWorks/PWReserveLabel
@onready var pw_required_tab_label    = $VBoxContainer/TabContainer/PublicWorks/PWRequiredLabel
@onready var pw_maint_required_label  = $VBoxContainer/TabContainer/TownBudget/PWMaintenanceRequiredLabel
@onready var pw_status_label          = $VBoxContainer/TabContainer/TownBudget/PWStatusLabel

@onready var tourism_active_label = $VBoxContainer/TabContainer/Tourism/TourismActiveLabel
@onready var tourism_income_label  = $VBoxContainer/TabContainer/Tourism/TourismIncomeLabel
@onready var tourism_progress_label = $VBoxContainer/TabContainer/Tourism/TourismProgressLabel
@onready var hotel_savings_label    = $VBoxContainer/TabContainer/Tourism/HotelSavingsLabel
@onready var hotel_permit_btn       = $VBoxContainer/TabContainer/Tourism/HotelPermitBtn

@onready var event_current_label = $VBoxContainer/TabContainer/Events/EventCurrentLabel
@onready var event_history_label = $VBoxContainer/TabContainer/Events/EventHistoryLabel

@onready var trust_label = $VBoxContainer/TabContainer/Trust/TrustLabel

@onready var fish_sat_label = $VBoxContainer/TabContainer/Satisfaction/FishSatLabel
@onready var forest_sat_label = $VBoxContainer/TabContainer/Satisfaction/ForestSatLabel
@onready var mine_sat_label = $VBoxContainer/TabContainer/Satisfaction/MineSatLabel


func _ready():
	background_manager = BackgroundManagerScript.new()
	fishery = preload("res://scripts/FisheryModel.gd").new()
	farm = preload("res://scripts/FarmModel.gd").new()
	town_budget = preload("res://scripts/TownBudgetModel.gd").new()
	forest = preload("res://scripts/ForestModel.gd").new()
	mine = preload("res://scripts/MineModel.gd").new()
	trust = preload("res://scripts/TrustModel.gd").new()
	governance = preload("res://scripts/GovernanceModel.gd").new()
	satisfaction = preload("res://scripts/SatisfactionModel.gd").new()
	political_weight = preload("res://scripts/PoliticalWeightModel.gd").new()
	surplus_allocation = preload("res://scripts/SurplusAllocationModel.gd").new()
	savings = preload("res://scripts/SavingsModel.gd").new()
	public_works = preload("res://scripts/PublicWorksModel.gd").new()
	debt = preload("res://scripts/DebtModel.gd").new()
	hotel = preload("res://scripts/HotelModel.gd").new()
	random_events = preload("res://scripts/RandomEventsModel.gd").new()
	market = preload("res://scripts/MarketModel.gd").new()
	action_economy = preload("res://scripts/ActionEconomyModel.gd").new()
	npc = preload("res://scripts/NPCModel.gd").new()
	committee_traits = preload("res://scripts/CommitteeTraitModel.gd").new()
	composition = preload("res://scripts/CommitteeCompositionModel.gd").new(npc)
	chapter = preload("res://scripts/ChapterModel.gd").new()
	budget_tab_ui = BudgetTabUI.new()
	budget_tab_ui.setup(self)
	committees_tab_ui = CommitteesTabUI.new()
	committees_tab_ui.setup(self)
	chapter_tab_ui = ChapterTabUI.new()
	chapter_tab_ui.setup(self)
	npc_tab_ui = NpcTabUI.new()
	npc_tab_ui.setup(self)
	action_panel_ui = ActionPanelUI.new()
	action_panel_ui.setup(self)
	sector_tabs_ui = SectorTabsUI.new()
	sector_tabs_ui.setup(self)
	dialogue_ui = DialogueUIScript.new()
	dialogue_ui.setup(self)
	music_manager = MusicManagerScript.new()
	music_manager.setup(self)
	# The debt comes first, so the chapter's opening snapshot already shows it.
	savings.farm_savings = -40.0
	chapter.start_chapter("farm_solvency", chapter_tab_ui.build_snapshot())
	committees_tab_ui.build_tab()
	chapter_tab_ui.build_tab()
	chapter_tab_ui.build_clock()
	_add_header_buttons()
	action_panel_ui.build_market_label()
	npc_tab_ui.build_directory()
	npc_tab_ui.wire_visit_menus()
	background_manager.setup(self)
	dialogue_ui.build()
	_refresh_all_ui()
	dialogue_ui.on_chapter_start()

# Repaints the entire dashboard from current model state. Called at startup and
# after a load. Uses neutral init dicts for update_display so the retrospective
# income/event labels show a clean baseline (they repopulate next End Season).
func _refresh_all_ui() -> void:
	chapter_tab_ui.refresh_tab()
	end_season_btn.text = "End Season"
	_update_action_panel()
	npc_tab_ui.refresh()
	committees_tab_ui.refresh()
	budget_tab_ui.update_slider_labels()
	update_investment_buttons()
	year_label.text = SEASONS[season] + " Year " + str(year)
	var fish_init := {"fish_stock": fishery.fish_stock, "total_harvest": 0.0, "income": 0.0, "collapse": fishery.fish_stock <= fishery.carrying_capacity * 0.05, "harvest_intensity": 0.0}
	var farm_init := {"soil_fertility": farm.soil_fertility, "yield": 0.0, "income": 0.0}
	var budget_init := {"tax_rate": 0.0, "tax_revenue": 0.0, "enforcement_budget": 0.0, "maintenance_budget": 0.0, "legal_budget": 0.0, "surplus": 0.0, "reserve_fund": surplus_allocation.reserve_fund, "pw_required": 0.0, "pw_is_funded": false}
	var forest_init := {"tree_stock": forest.tree_stock, "harvest": 0.0, "fire_event": false, "income": 0.0, "logging_intensity": 0.0}
	var mine_init := {"mine_capacity": mine.mine_capacity, "repair_progress": mine.repair_progress, "is_open": mine.is_open, "income": 0.0}
	var trust_init := {"trust": trust.trust, "surplus_delta": 0.0, "collapse_delta": 0.0, "fire_delta": 0.0, "fish_low_delta": 0.0, "forest_low_delta": 0.0, "ecology_delta": 0.0, "works_delta": 0.0, "debt_delta": 0.0}
	var sat_init := {"fish_satisfaction": satisfaction.fish_satisfaction, "forest_satisfaction": satisfaction.forest_satisfaction, "mine_satisfaction": satisfaction.mine_satisfaction, "fish_bd": {"income": 0.0, "shock": 0.0, "sustain": 0.0, "trust": 0.0, "reversion": 0.0}, "forest_bd": {"income": 0.0, "shock": 0.0, "sustain": 0.0, "trust": 0.0, "reversion": 0.0}, "mine_bd": {"income": 0.0, "shock": 0.0, "trust": 0.0, "reversion": 0.0}, "fish_debt": 0.0, "forest_debt": 0.0, "mine_debt": 0.0}
	var sav_init := {"fishery_savings": savings.fishery_savings, "farm_savings": savings.farm_savings, "forest_savings": savings.forest_savings, "mine_savings": savings.mine_savings, "fishery_maintenance": savings.get_fishery_maintenance(), "farm_maintenance": savings.get_farm_maintenance(), "forest_maintenance": savings.get_forest_maintenance(), "mine_maintenance": savings.get_mine_maintenance()}
	var hotel_init := {"tourism_active": hotel.tourism_active, "tourism_income": 0.0, "construction_progress": hotel.construction_progress}
	update_display(fish_init, farm_init, budget_init, forest_init, mine_init, trust_init, sat_init, sav_init, hotel_init)
	if background_manager != null:
		background_manager.refresh_for_state(0.0)
		music_manager.refresh()

func realize_season():
	# Phase A: produce income/savings/tax using LAST council's allocations (production lag).
	# Fire roll, public-works trust impact, and trust/satisfaction updates are deferred to apply_consequences.
	if _pending_chapter_start != "":
		chapter.start_chapter(_pending_chapter_start, chapter_tab_ui.build_snapshot(), chapter_flags)
		_pending_chapter_start = ""
		dialogue_ui.on_chapter_start()
	prev_trust = trust.trust
	prev_fish_sat = satisfaction.fish_satisfaction
	prev_forest_sat = satisfaction.forest_satisfaction
	prev_mine_sat = satisfaction.mine_satisfaction

	var institutional_multiplier: float = trust.get_multiplier()
	var nature_health: float = (fishery.fish_stock + forest.tree_stock) / (fishery.carrying_capacity + forest.carrying_capacity)

	var ev: Dictionary = random_events.roll_season(season, {
		"mine_open": mine.is_open,
		"repair_progress": mine.repair_progress,
		"hotel_active": hotel.tourism_active,
		"hotel_construction": hotel.construction_progress,
		"year": year,
	})
	last_event = ev
	var ef: Dictionary = ev["effects"]
	fishery.fish_stock = clampf(fishery.fish_stock + float(ef["fish_stock_delta"]), 0.0, fishery.carrying_capacity)
	if mine.is_open:
		mine.mine_capacity = clampf(mine.mine_capacity + float(ef["mine_capacity_delta"]), 0.0, mine.capacity_ceiling)
	else:
		mine.repair_progress = clampf(mine.repair_progress + float(ef["mine_repair_delta"]), 0.0, 100.0)
	if not hotel.tourism_active:
		hotel.construction_progress = clampf(hotel.construction_progress + float(ef["hotel_construction_delta"]), 0.0, hotel.CONSTRUCTION_COST)
	surplus_allocation.reserve_fund += float(ef["reserve_delta"])

	var hotel_budget_in: float = prev_legal_budget * prev_eff if _tourism_phase_active() else 0.0
	var hotel_result = hotel.update_year(
		trust.trust, hotel_budget_in, institutional_multiplier,
		fishery.fish_stock, fishery.carrying_capacity,
		forest.tree_stock, forest.carrying_capacity,
		float(ef["hotel_income_mult"])
	)

	var s_farm_recovery_boost: float  = 1.5  if season == 0 else 0.0
	var s_farm_yield_mult: float      = 0.60 if season == 3 else 1.0
	var s_fish_extra_restock: float   = 4.0  if season == 3 else 0.0
	var s_fish_income_mult: float     = 1.10 if season == 2 else 1.0
	var s_forest_fire_pressure: float = 0.05 if season == 1 else 0.0
	var s_forest_income_mult: float   = 1.05 if season == 2 else 1.0

	s_farm_recovery_boost  += float(ef["farm_recovery_boost"])
	s_farm_yield_mult      *= float(ef["farm_yield_mult"])
	s_fish_extra_restock   += float(ef["fish_extra_restock"])
	s_fish_income_mult     *= float(ef["fishery_income_mult"])
	s_forest_fire_pressure += float(ef["forest_fire_pressure"])
	s_forest_income_mult   *= float(ef["forest_income_mult"])

	fishery.premium_unlocked = savings.premium_fishery_unlocked
	forest.hardwood_unlocked = savings.hardwood_program_unlocked
	mine.high_grade_unlocked = savings.high_grade_ore_unlocked
	var specialty_share: float = specialty_share_slider.value if savings.specialty_crop_unlocked else 0.0
	var fish_profile: Dictionary = composition.get_committee_profile("fishery", npc, committee_traits)
	var forest_profile: Dictionary = composition.get_committee_profile("forest", npc, committee_traits)
	var mine_profile: Dictionary = composition.get_committee_profile("mine", npc, committee_traits)
	var fish_eff_aff: float = composition.get_effective_affection("fishery", npc)
	var forest_eff_aff: float = composition.get_effective_affection("forest", npc)
	var mine_eff_aff: float = composition.get_effective_affection("mine", npc)
	var fish_result = fishery.update_year(satisfaction.fish_satisfaction, trust.trust, prev_enf_budget * prev_eff, institutional_multiplier, savings.fishery_hab_level, savings.fishery_enf_level, hotel_result["illegal_pressure"], s_fish_extra_restock, s_fish_income_mult, savings.fishery_gear_level, float(ef["fishery_premium_mult"]), fish_profile)
	var farm_result = farm.update_year(cropintensity_slider.value, fertilizer_slider.value, savings.farm_fert_level, savings.farm_rec_level, s_farm_recovery_boost, s_farm_yield_mult, specialty_share)
	var forest_result = forest.update_year(satisfaction.forest_satisfaction, trust.trust, institutional_multiplier, savings.forest_seed_level, s_forest_income_mult, savings.forest_eff_level, float(ef["forest_premium_mult"]), forest_profile)
	var mine_result = mine.update_year(prev_legal_budget * prev_eff, institutional_multiplier, savings.mine_tech_level, savings.mine_auto_level, savings.mine_safety_level, satisfaction.mine_satisfaction, trust.trust, float(ef["mine_premium_mult"]), mine_profile)

	var sav_result = savings.update_year(farm_result["income"] * prev_im, fish_result["income"] * prev_im, forest_result["income"] * prev_im, mine_result["income"] * prev_im, hotel_result["tourism_income"] * prev_im, fish_eff_aff, forest_eff_aff, mine_eff_aff)

	var debt_result = debt.apply_debt(
		savings.farm_savings, savings.fishery_savings, savings.forest_savings,
		savings.mine_savings, surplus_allocation.reserve_fund
	)
	savings.farm_savings            += debt_result["farm_interest"]
	savings.fishery_savings         += debt_result["fishery_interest"]
	savings.forest_savings          += debt_result["forest_interest"]
	savings.mine_savings            += debt_result["mine_interest"]
	surplus_allocation.reserve_fund += debt_result["town_interest"]
	sav_result["farm_savings"]     = savings.farm_savings
	sav_result["fishery_savings"]  = savings.fishery_savings
	sav_result["forest_savings"]   = savings.forest_savings
	sav_result["mine_savings"]     = savings.mine_savings

	# Tax base switched to CURRENT season's gross income (was prev_total_income).
	var current_total_income: float = (
		maxf(0.0, sav_result["farm_net"]) + maxf(0.0, sav_result["fishery_net"]) +
		maxf(0.0, sav_result["forest_net"]) + maxf(0.0, sav_result["mine_net"]) +
		maxf(0.0, hotel_result["tourism_income"])
	)
	# Chapter 4 outcome permanently scales the town's tax base (austerity on revocation,
	# a modest boost on a saved charter). No-op at 1.0 for all earlier chapters.
	var taxable_income: float = current_total_income * charter_income_multiplier
	var budget_result = town_budget.update_year(taxable_income, trust.trust)
	var pol_result = political_weight.compute_allocations(
		fish_result["income"], forest_result["income"], mine_result["income"], farm_result["income"],
		satisfaction.fish_satisfaction, satisfaction.forest_satisfaction, satisfaction.mine_satisfaction,
		budget_result["tax_revenue"], trust.trust
	)

	prev_total_income = current_total_income
	prev_fish_income   = fish_result["income"]
	prev_forest_income = forest_result["income"]
	prev_mine_income   = mine_result["income"]
	prev_farm_income   = farm_result["income"]
	prev_illegal_harvest = fish_result["illegal_harvest"]

	pending = {
		"fish_result": fish_result,
		"farm_result": farm_result,
		"forest_result": forest_result,
		"mine_result": mine_result,
		"hotel_result": hotel_result,
		"sav_result": sav_result,
		"debt_result": debt_result,
		"budget_result": budget_result,
		"pol_result": pol_result,
		"ef": ef,
		"institutional_multiplier": institutional_multiplier,
		"nature_health": nature_health,
		"extra_fire_pressure": hotel_result["fire_pressure"] + s_forest_fire_pressure,
	}

	# Preliminary council display: show realized incomes + committee split + reserve, no fire/pw effects yet.
	var preview_budget := {
		"tax_revenue": budget_result["tax_revenue"],
		"tax_rate": budget_result["tax_rate"],
		"enforcement_budget": pol_result["enforcement_budget"],
		"maintenance_budget": pol_result["maintenance_budget"],
		"legal_budget": pol_result["legal_budget"],
		"surplus": pol_result["surplus"],
		"reserve_fund": surplus_allocation.reserve_fund,
		"pw_required": 0.0,
		"pw_is_funded": false,
	}
	var trust_preview := {
		"trust": trust.trust,
		"surplus_delta": 0.0, "collapse_delta": 0.0, "fire_delta": 0.0,
		"fish_low_delta": 0.0, "forest_low_delta": 0.0, "ecology_delta": 0.0,
		"works_delta": 0.0, "debt_delta": 0.0,
	}
	var sat_preview := {
		"fish_satisfaction": satisfaction.fish_satisfaction,
		"forest_satisfaction": satisfaction.forest_satisfaction,
		"mine_satisfaction": satisfaction.mine_satisfaction,
		"fish_bd": {"income": 0.0, "shock": 0.0, "sustain": 0.0, "trust": 0.0, "reversion": 0.0},
		"forest_bd": {"income": 0.0, "shock": 0.0, "sustain": 0.0, "trust": 0.0, "reversion": 0.0},
		"mine_bd": {"income": 0.0, "shock": 0.0, "trust": 0.0, "reversion": 0.0},
		"fish_debt": 0.0, "forest_debt": 0.0, "mine_debt": 0.0,
	}
	update_display(fish_result, farm_result, preview_budget, forest_result, mine_result, trust_preview, sat_preview, sav_result, hotel_result)

func apply_consequences():
	# Phase C: read council's slider state, run public works, roll fire, then apply trust/satisfaction.
	var p: Dictionary = pending
	if p.is_empty():
		return
	var legal_active: bool = (not mine.is_open) or _tourism_phase_active()
	var pol_result: Dictionary = p["pol_result"]
	var alloc_result = surplus_allocation.allocate_surplus(
		pol_result["enforcement_budget"], pol_result["maintenance_budget"], pol_result["legal_budget"],
		pol_result["surplus"],
		enf_share_slider.value, maint_share_slider.value,
		(legal_share_slider.value if legal_active else 0.0), reserve_share_slider.value
	)

	var pw = public_works.get_effects(alloc_result["maintenance_budget"], p["nature_health"])
	var eff: float = pw["budget_efficiency"]
	var im: float = pw["income_multiplier"]

	# Fire roll uses THIS council's maintenance allocation (consequence directly tied to player's choice).
	var fire_roll: Dictionary = forest.roll_fire(
		alloc_result["maintenance_budget"] * eff, p["institutional_multiplier"],
		savings.forest_fire_level, p["extra_fire_pressure"]
	)
	var forest_result: Dictionary = p["forest_result"]
	forest_result["fire_event"] = fire_roll["fire_event"]
	forest_result["tree_stock"] = fire_roll["tree_stock"]
	music_manager.note_disasters(fire_roll["fire_event"], prev_fire_event, p["fish_result"]["collapse"])
	prev_fire_event = fire_roll["fire_event"]

	var fish_result: Dictionary = p["fish_result"]
	var ef: Dictionary = p["ef"]
	var debt_result: Dictionary = p["debt_result"]
	var budget_result: Dictionary = p["budget_result"]

	# MVPv6: legacy mayor-affection slot now receives civic effective affection.
	# Trait-driven trust_delta_per_season from each committee profile is summed and applied after.
	var trust_result = trust.update_year(
		pol_result["surplus"],
		fish_result["collapse"],
		forest_result["fire_event"],
		fish_result["fish_stock"],
		fishery.carrying_capacity,
		forest_result["tree_stock"],
		forest.carrying_capacity,
		pw["trust_bonus"],
		sector_tabs_ui.civic_aff()
	)
	var committee_trust_delta: float = 0.0
	for cid in composition.COMMITTEES:
		var prof: Dictionary = composition.get_committee_profile(cid, npc, committee_traits)
		committee_trust_delta += float(prof.get("trust_delta_per_season", 0.0))
	trust.trust = clampf(trust.trust + debt_result["trust_delta"] + float(ef["trust_delta"]) + committee_trust_delta, 0.0, 100.0)
	trust_result["trust"] = trust.trust
	trust_result["debt_delta"] = debt_result["trust_delta"]

	var mine_result: Dictionary = p["mine_result"]
	var sat_result = satisfaction.update_year(
		fish_result["income"], forest_result["income"], mine_result["income"],
		budget_result["tax_rate"],
		fish_result["collapse"], forest_result["fire_event"],
		fish_result["fish_stock"], fishery.carrying_capacity,
		forest_result["tree_stock"], forest.carrying_capacity,
		mine_result["is_open"], mine_result["mine_capacity"], mine_result["repair_progress"],
		trust_result["trust"],
		pw["community_hall_active"]
	)
	var event_sat_delta: float = float(ef["committee_satisfaction_delta"])
	satisfaction.fish_satisfaction   = clampf(satisfaction.fish_satisfaction   + debt_result["fish_sat_delta"] + event_sat_delta,   0.0, 100.0)
	satisfaction.forest_satisfaction = clampf(satisfaction.forest_satisfaction + debt_result["forest_sat_delta"] + event_sat_delta, 0.0, 100.0)
	satisfaction.mine_satisfaction   = clampf(satisfaction.mine_satisfaction   + debt_result["mine_sat_delta"] + event_sat_delta,   0.0, 100.0)
	sat_result["fish_satisfaction"]   = satisfaction.fish_satisfaction
	sat_result["forest_satisfaction"] = satisfaction.forest_satisfaction
	sat_result["mine_satisfaction"]   = satisfaction.mine_satisfaction
	sat_result["fish_debt"]           = debt_result["fish_sat_delta"]
	sat_result["forest_debt"]         = debt_result["forest_sat_delta"]
	sat_result["mine_debt"]           = debt_result["mine_sat_delta"]

	# Cache this council's allocations + PW multipliers for next realize_season's production inputs.
	prev_enf_budget = alloc_result["enforcement_budget"]
	prev_maint_budget = alloc_result["maintenance_budget"]
	prev_legal_budget = alloc_result["legal_budget"]
	prev_eff = eff
	prev_im = im

	var display_budget := {
		"tax_revenue": budget_result["tax_revenue"],
		"tax_rate": budget_result["tax_rate"],
		"enforcement_budget": alloc_result["enforcement_budget"],
		"maintenance_budget": alloc_result["maintenance_budget"],
		"legal_budget": alloc_result["legal_budget"],
		"surplus": pol_result["surplus"],
		"reserve_fund": surplus_allocation.reserve_fund,
		"pw_required": pw["required_maintenance"],
		"pw_is_funded": pw["is_fully_funded"],
	}
	update_display(fish_result, p["farm_result"], display_budget, forest_result, mine_result, trust_result, sat_result, p["sav_result"], p["hotel_result"])
	var chapter_result: Dictionary = chapter.on_season_end(chapter_tab_ui.build_snapshot())
	_apply_chapter_result(chapter_result)
	chapter_tab_ui.refresh_tab()
	background_manager.refresh_for_state()
	pending = {}
	composition.reset_swaps()

func _tourism_phase_active() -> bool:
	return mine.is_open and trust.trust >= HotelModel.TRUST_THRESHOLD

func update_investment_buttons() -> void:
	sector_tabs_ui.update_investment_buttons()

func _on_pw_invest_pressed(project: String) -> void:
	sector_tabs_ui.on_pw_invest_pressed(project)

func _on_invest_pressed(upgrade_name: String) -> void:
	sector_tabs_ui.on_invest_pressed(upgrade_name)

func _refresh_after_purchase() -> void:
	sector_tabs_ui.refresh_after_purchase()

func _set_debt_color(label: Label, value: float) -> void:
	sector_tabs_ui.set_debt_color(label, value)

func update_display(fish_result, farm_result, budget_result, forest_result, mine_result, trust_result, sat_result, sav_result, hotel_result) -> void:
	sector_tabs_ui.update_display(fish_result, farm_result, budget_result, forest_result, mine_result, trust_result, sat_result, sav_result, hotel_result)

func _on_button_pressed() -> void:
	if action_economy.is_council_phase():
		apply_consequences()
		season = (season + 1) % 4
		if season == 0:
			year += 1
		market.advance(random_events.roll_prices(market.GOODS))
		_apply_prices()
		action_economy.reset()
		dialogue_ui.on_new_season()
		music_manager.offer_cue("season_turn")
		music_manager.refresh()  # after the season advances, or last season's track would play
		year_label.text = SEASONS[season] + " Year " + str(year)
		_update_action_panel()
		update_investment_buttons()
		return
	if not action_economy.is_week_complete():
		return
	if action_economy.is_season_complete():
		realize_season()
		action_economy.enter_council()
		dialogue_ui.on_council()
		music_manager.offer_cue("council")
		music_manager.refresh()
	else:
		action_economy.advance_week()
	_update_action_panel()
	update_investment_buttons()

func _apply_prices() -> void:
	fishery.fish_price = market.price("fish")
	forest.wood_price = market.price("timber")
	mine.ore_price = market.price("ore")
	farm.crop_price = market.price("produce")

func _on_work_on_farm_pressed() -> void:
	action_panel_ui.work_on_farm_pressed()

func _on_extract_forest_pressed() -> void:
	action_panel_ui.extract_forest_pressed()

func _on_extract_fishery_pressed() -> void:
	action_panel_ui.extract_fishery_pressed()

func _on_extract_mine_pressed() -> void:
	action_panel_ui.extract_mine_pressed()

func _on_visit_town_pressed() -> void:
	action_panel_ui.visit_town_pressed()

func _on_visit_hotel_pressed() -> void:
	action_panel_ui.visit_hotel_pressed()

func _update_action_panel() -> void:
	action_panel_ui.refresh()

func _at_season_boundary() -> bool:
	return action_panel_ui.at_season_boundary()

func _on_fertilizer_slider_value_changed(_value: float) -> void:
	budget_tab_ui.on_fertilizer_slider_value_changed(_value)

func _on_crop_intensity_slider_value_changed(_value: float) -> void:
	budget_tab_ui.on_crop_intensity_slider_value_changed(_value)

func _on_specialty_share_slider_value_changed(_value: float) -> void:
	budget_tab_ui.on_specialty_share_slider_value_changed(_value)

func _on_enf_share_slider_value_changed(_value: float) -> void:
	budget_tab_ui.on_enf_share_slider_value_changed(_value)

func _on_maint_share_slider_value_changed(_value: float) -> void:
	budget_tab_ui.on_maint_share_slider_value_changed(_value)

func _on_legal_share_slider_value_changed(_value: float) -> void:
	budget_tab_ui.on_legal_share_slider_value_changed(_value)

func _on_reserve_share_slider_value_changed(_value: float) -> void:
	budget_tab_ui.on_reserve_share_slider_value_changed(_value)

# --- MVPv6 Committees tab (built programmatically; no .tscn changes) ---

var committees_label: Label
var candidate_option: OptionButton
var seat_option: OptionButton
var appoint_btn: Button
var committees_status_label: Label
var fish_breakdown_label: Label
var forest_breakdown_label: Label
var chapter_title_label: Label
var chapter_status_label: Label
var chapter_description_label: Label
var chapter_primary_header: Label
var chapter_primary_label: Label
var chapter_optional_header: Label
var chapter_optional_label: Label
var chapter_warnings_header: Label
var chapter_warnings_label: Label
var chapter_outcome_label: Label
var chapter_clock_label: Label

func _apply_chapter_result(result: Dictionary) -> void:
	if not bool(result.get("chapter_finished", false)):
		return
	var delta: float = float(result.get("trust_delta", 0.0))
	trust.trust = clampf(trust.trust + delta, 0.0, 100.0)
	var f: Dictionary = result.get("flags", {})
	for k in f:
		chapter_flags[k] = f[k]
	dialogue_ui.on_chapter_outcome(result)
	music_manager.on_chapter_outcome(result)
	var finished_chapter_id: String = String(result.get("chapter_id", ""))
	if finished_chapter_id == "farm_solvency":
		var outcome: String = String(result.get("outcome", ""))
		var mayor_delta: float = 0.0
		match outcome:
			"success": mayor_delta = 5.0
			"partial": mayor_delta = 2.0
			_: mayor_delta = 0.0
		if mayor_delta != 0.0 and npc != null:
			npc.apply_affection_delta("civic_mayor", mayor_delta)
		_pending_chapter_start = "emergency_caretaker"
	elif finished_chapter_id == "emergency_caretaker":
		# Fail-forward: Chapter 2 starts regardless of the charter review's outcome.
		_pending_chapter_start = "mine_reopening"
	elif finished_chapter_id == "mine_reopening":
		var ceiling: float = float(result.get("mine_ceiling", 0.0))
		if ceiling > 0.0:
			mine.apply_shoestring(ceiling)
			_refresh_after_purchase()
		# Fail-forward: Chapter 3 starts regardless of the mine's outcome.
		_pending_chapter_start = "hotel_resort"
	elif finished_chapter_id == "hotel_resort":
		var mult: float = float(result.get("hotel_demand_multiplier", 0.0))
		if mult > 0.0:
			if bool(result.get("hotel_force_open", false)):
				hotel.apply_budget_motel(mult)
			else:
				hotel.demand_multiplier = mult
			_refresh_after_purchase()
		# Fail-forward: Chapter 4 (the terminal charter review) starts regardless of the resort's outcome.
		_pending_chapter_start = "town_charter"
	elif finished_chapter_id == "town_charter":
		# Terminal chapter: apply the permanent income lever + reserve wipe; nothing chains after.
		var charter_mult: float = float(result.get("charter_income_multiplier", 1.0))
		if charter_mult > 0.0:
			charter_income_multiplier = charter_mult
		if bool(result.get("charter_reserve_wipe", false)):
			surplus_allocation.reserve_fund = 0.0
		_refresh_after_purchase()


func _civic_locked() -> bool:
	return chapter != null and chapter.is_active() and chapter.current_chapter_id == "farm_solvency"




# --- Save / Load v1 (single slot, season-boundary only) ---

func _add_header_buttons() -> void:
	var header := $VBoxContainer/HBoxContainer
	save_btn = Button.new()
	save_btn.text = "Save"
	save_btn.pressed.connect(_on_save_pressed)
	header.add_child(save_btn)
	load_btn = Button.new()
	load_btn.text = "Load"
	load_btn.pressed.connect(_on_load_pressed)
	header.add_child(load_btn)
	save_status_label = Label.new()
	header.add_child(save_status_label)
	music_manager.add_volume_control(header)

func _set_save_status(msg: String) -> void:
	if save_status_label != null:
		save_status_label.text = msg

func _model_refs() -> Dictionary:
	return {
		"fishery": fishery, "farm": farm, "forest": forest, "mine": mine,
		"trust": trust, "satisfaction": satisfaction, "savings": savings,
		"surplus_allocation": surplus_allocation, "hotel": hotel,
		"public_works": public_works, "random_events": random_events,
		"market": market,
		"npc": npc, "composition": composition, "chapter": chapter,
	}

func _save_ctx() -> Dictionary:
	return {
		"year": year,
		"season": season,
		"chapter_flags": chapter_flags,
		"pending_chapter_start": _pending_chapter_start,
		"charter_income_multiplier": charter_income_multiplier,
		"last_event": last_event,
		"prev": {
			"prev_total_income": prev_total_income,
			"prev_fish_income": prev_fish_income,
			"prev_forest_income": prev_forest_income,
			"prev_mine_income": prev_mine_income,
			"prev_farm_income": prev_farm_income,
			"prev_illegal_harvest": prev_illegal_harvest,
			"prev_fire_event": prev_fire_event,
			"prev_trust": prev_trust,
			"prev_fish_sat": prev_fish_sat,
			"prev_forest_sat": prev_forest_sat,
			"prev_mine_sat": prev_mine_sat,
			"prev_enf_budget": prev_enf_budget,
			"prev_maint_budget": prev_maint_budget,
			"prev_legal_budget": prev_legal_budget,
			"prev_eff": prev_eff,
			"prev_im": prev_im,
		},
		"sliders": {
			"crop_intensity": cropintensity_slider.value,
			"fertilizer": fertilizer_slider.value,
			"specialty_share": specialty_share_slider.value,
			"enf_share": enf_share_slider.value,
			"maint_share": maint_share_slider.value,
			"legal_share": legal_share_slider.value,
			"reserve_share": reserve_share_slider.value,
		},
		"models": _model_refs(),
	}

func _serialize_game() -> Dictionary:
	return SaveGameService.build_save_dict(_save_ctx())

func _on_save_pressed() -> void:
	if not _at_season_boundary():
		_set_save_status("Can only save at the start of a season")
		return
	if not SaveGameService.save_to_disk(_save_ctx()):
		_set_save_status("Save failed")
		return
	_set_save_status("Saved ✓")
	_update_action_panel()

func _on_load_pressed() -> void:
	if not FileAccess.file_exists(SaveGameService.SAVE_PATH):
		_set_save_status("No save found")
		return
	var parsed: Dictionary = SaveGameService.read_and_validate()
	if parsed.is_empty():
		_set_save_status("Save file corrupt or version mismatch")
		return
	_deserialize_game(parsed)
	_set_save_status("Loaded ✓")

func _deserialize_game(parsed: Dictionary) -> void:
	SaveGameService.apply_models(parsed, _model_refs())
	_apply_prices()
	year = int(parsed.get("year", year))
	season = int(parsed.get("season", season))
	chapter_flags = (parsed.get("chapter_flags", {})).duplicate(true)
	_pending_chapter_start = String(parsed.get("pending_chapter_start", ""))
	charter_income_multiplier = float(parsed.get("charter_income_multiplier", 1.0))
	last_event = (parsed.get("last_event", last_event)).duplicate(true)
	var p: Dictionary = parsed.get("prev", {})
	prev_total_income = float(p.get("prev_total_income", prev_total_income))
	prev_fish_income = float(p.get("prev_fish_income", prev_fish_income))
	prev_forest_income = float(p.get("prev_forest_income", prev_forest_income))
	prev_mine_income = float(p.get("prev_mine_income", prev_mine_income))
	prev_farm_income = float(p.get("prev_farm_income", prev_farm_income))
	prev_illegal_harvest = float(p.get("prev_illegal_harvest", prev_illegal_harvest))
	prev_fire_event = bool(p.get("prev_fire_event", prev_fire_event))
	prev_trust = float(p.get("prev_trust", prev_trust))
	prev_fish_sat = float(p.get("prev_fish_sat", prev_fish_sat))
	prev_forest_sat = float(p.get("prev_forest_sat", prev_forest_sat))
	prev_mine_sat = float(p.get("prev_mine_sat", prev_mine_sat))
	prev_enf_budget = float(p.get("prev_enf_budget", prev_enf_budget))
	prev_maint_budget = float(p.get("prev_maint_budget", prev_maint_budget))
	prev_legal_budget = float(p.get("prev_legal_budget", prev_legal_budget))
	prev_eff = float(p.get("prev_eff", prev_eff))
	prev_im = float(p.get("prev_im", prev_im))
	var s: Dictionary = parsed.get("sliders", {})
	cropintensity_slider.value = float(s.get("crop_intensity", cropintensity_slider.value))
	fertilizer_slider.value = float(s.get("fertilizer", fertilizer_slider.value))
	specialty_share_slider.value = float(s.get("specialty_share", specialty_share_slider.value))
	enf_share_slider.value = float(s.get("enf_share", enf_share_slider.value))
	maint_share_slider.value = float(s.get("maint_share", maint_share_slider.value))
	legal_share_slider.value = float(s.get("legal_share", legal_share_slider.value))
	reserve_share_slider.value = float(s.get("reserve_share", reserve_share_slider.value))
	action_economy.reset()
	dialogue_ui.reset()
	music_manager.reset()
	_refresh_all_ui()
