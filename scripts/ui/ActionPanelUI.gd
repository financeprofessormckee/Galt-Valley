class_name ActionPanelUI
extends RefCounted

const EXTRACT_TRUST_COST: float = 0.5
const VISIT_TOWN_TRUST_GAIN: float = 1.0

var main: Control

func setup(m: Control) -> void:
	main = m

func at_season_boundary() -> bool:
	return main.action_economy.current_week == 1 and main.action_economy.actions_used == 0 and not main.action_economy.is_council_phase()

func build_market_label() -> void:
	main.market_label = Label.new()
	var panel: Node = main.slot_progress_label.get_parent()
	panel.add_child(main.market_label)
	panel.move_child(main.market_label, main.slot_progress_label.get_index() + 1)

func work_on_farm_pressed() -> void:
	if main.action_economy.is_week_complete():
		return
	main.farm.apply_labor_action()
	main.action_economy.advance()
	main._refresh_after_purchase()
	main._update_action_panel()

func extract_forest_pressed() -> void:
	if main.action_economy.is_week_complete():
		return
	var r: Dictionary = main.forest.apply_player_extract()
	main.savings.forest_savings += float(r.get("income", 0.0))
	main.trust.apply_player_action_delta(-EXTRACT_TRUST_COST)
	main.action_economy.advance()
	main._refresh_after_purchase()
	main._update_action_panel()

func extract_fishery_pressed() -> void:
	if main.action_economy.is_week_complete():
		return
	var r: Dictionary = main.fishery.apply_player_extract()
	main.savings.fishery_savings += float(r.get("income", 0.0))
	main.trust.apply_player_action_delta(-EXTRACT_TRUST_COST)
	main.action_economy.advance()
	main._refresh_after_purchase()
	main._update_action_panel()

func extract_mine_pressed() -> void:
	if main.action_economy.is_week_complete() or not main.mine.is_open:
		return
	var r: Dictionary = main.mine.apply_player_extract()
	main.savings.mine_savings += float(r.get("income", 0.0))
	main.trust.apply_player_action_delta(-EXTRACT_TRUST_COST)
	main.action_economy.advance()
	main._refresh_after_purchase()
	main._update_action_panel()

func visit_town_pressed() -> void:
	if main.action_economy.is_week_complete():
		return
	main.trust.apply_player_action_delta(VISIT_TOWN_TRUST_GAIN)
	main.action_economy.advance()
	main._refresh_after_purchase()
	main._update_action_panel()

func visit_hotel_pressed() -> void:
	if main.action_economy.is_week_complete() or not main.hotel.tourism_active:
		return
	var r: Dictionary = main.hotel.apply_player_visit()
	var cost: float = float(r.get("cost", 0.0))
	if main.savings.farm_savings < cost:
		return
	main.savings.farm_savings -= cost
	main.savings.hotel_savings += float(r.get("income", 0.0))
	main.trust.apply_player_action_delta(float(r.get("trust_delta", 0.0)))
	var affection_before: float = main.npc.get_affection("tourism_developer")
	main.npc.apply_visit("tourism_developer")
	main.action_economy.advance()
	main._refresh_after_purchase()
	main._update_action_panel()
	main.dialogue_ui.on_visit("tourism_developer", affection_before)

func refresh() -> void:
	main.chapter_tab_ui.update_clock()
	var council: bool = main.action_economy.is_council_phase()
	main.current_slot_label.text = "This action: " + ("— Council Phase —" if council else main.action_economy.current_slot_label())
	main.slot_progress_label.text = ("Council Phase — allocate surplus and approve investments, then Begin Next Season" if council else main.action_economy.slot_progress_label())
	main.market_label.text = main.market.describe()
	main.extract_forest_btn.text = "Extract Forest ($%d)" % roundi(ForestModel.PLAYER_EXTRACT_PRICE * main.forest.wood_price)
	main.extract_fishery_btn.text = "Extract Fishery ($%d)" % roundi(FisheryModel.PLAYER_EXTRACT_PRICE * main.fishery.fish_price)
	main.extract_mine_btn.text = "Extract Mine ($%d)" % roundi(MineModel.PLAYER_EXTRACT_PRICE * main.mine.ore_price)
	var week_done: bool = main.action_economy.is_week_complete()
	var actions_locked: bool = council or week_done
	main.work_on_farm_btn.disabled = actions_locked
	main.extract_forest_btn.disabled = actions_locked
	main.extract_fishery_btn.disabled = actions_locked
	main.extract_mine_btn.disabled = actions_locked or not main.mine.is_open
	main.visit_town_btn.disabled = actions_locked
	main.visit_hotel_btn.disabled = actions_locked or not main.hotel.tourism_active or main.savings.farm_savings < HotelModel.PLAYER_VISIT_COST
	main.visit_mayor_btn.disabled = actions_locked
	main.visit_forest_rep_btn.disabled = actions_locked
	main.visit_fishery_rep_btn.disabled = actions_locked
	main.visit_mine_rep_btn.disabled = actions_locked
	main.npc_tab_ui.rebuild_visit_menu(main.visit_mayor_btn, "civic")
	main.npc_tab_ui.rebuild_visit_menu(main.visit_forest_rep_btn, "forest")
	main.npc_tab_ui.rebuild_visit_menu(main.visit_fishery_rep_btn, "fishery")
	main.npc_tab_ui.rebuild_visit_menu(main.visit_mine_rep_btn, "mine")
	if council:
		main.end_season_btn.disabled = false
		main.end_season_btn.text = "Begin Next Season"
	elif main.action_economy.is_season_complete():
		main.end_season_btn.disabled = false
		main.end_season_btn.text = "Convene Council"
	else:
		main.end_season_btn.disabled = not week_done
		main.end_season_btn.text = "End Week"
	var sliders_editable: bool = council and not main._civic_locked()
	main.enf_share_slider.editable = sliders_editable
	main.maint_share_slider.editable = sliders_editable
	main.legal_share_slider.editable = sliders_editable
	main.reserve_share_slider.editable = sliders_editable
	if main.save_btn != null:
		main.save_btn.disabled = not at_season_boundary()
		main.load_btn.disabled = not FileAccess.file_exists(SaveGameService.SAVE_PATH)
	update_calendar()
	main.committees_tab_ui.refresh()

func update_calendar() -> void:
	var labels: Array = [main.week_label_1, main.week_label_2, main.week_label_3, main.week_label_4]
	var current: int = main.action_economy.current_week
	var used: int = main.action_economy.actions_used
	for i in range(4):
		var week_num: int = i + 1
		var dots: String
		if week_num < current:
			dots = "● ● ●"
		elif week_num > current:
			dots = "○ ○ ○"
		else:
			dots = ""
			for j in range(3):
				dots += ("● " if j < used else "○ ")
			dots = dots.strip_edges()
		labels[i].text = "Week " + str(week_num) + "\n" + dots
		labels[i].modulate = Color(1, 0.95, 0.4) if week_num == current else Color(1, 1, 1)
