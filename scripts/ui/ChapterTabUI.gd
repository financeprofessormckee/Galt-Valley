class_name ChapterTabUI
extends RefCounted

var main: Control

func setup(m: Control) -> void:
	main = m

func build_snapshot() -> Dictionary:
	var composition = main.composition
	var chapter = main.chapter
	var savings = main.savings
	var farm = main.farm
	var forest = main.forest
	var fishery = main.fishery
	var seats: int = composition.count_local_committee_seats(main.npc) if composition != null else 0
	var invest_n: int = int(chapter.event_counts.get("investments_purchased", 0)) if chapter != null else 0
	var pw_n: int = int(chapter.event_counts.get("public_works_purchased", 0)) if chapter != null else 0
	var farm_sav: float = savings.farm_savings if savings != null else 0.0
	var soil: float = farm.soil_fertility if farm != null else 0.0
	return {
		"trust": main.trust.trust,
		"reserve_fund": main.surplus_allocation.reserve_fund,
		"fishery_satisfaction": main.satisfaction.fish_satisfaction,
		"forest_satisfaction": main.satisfaction.forest_satisfaction,
		"mine_satisfaction": main.satisfaction.mine_satisfaction,
		"fish_stock": fishery.fish_stock,
		"forest_health": forest.tree_stock,
		"mine_open": main.mine.is_open,
		"repair_progress": main.mine.repair_progress,
		"mine_capacity": main.mine.mine_capacity,
		"hotel_active": main.hotel.tourism_active if main.hotel != null else false,
		"hotel_construction": main.hotel.construction_progress if main.hotel != null else 0.0,
		# env_quality mirrors HotelModel.FOREST_WEIGHT (0.6) / FISH_WEIGHT (0.4); literals
		# inlined to avoid the class_name-const parse-time pitfall (see MEMORY.md).
		"env_quality": (0.6 * (forest.tree_stock / forest.carrying_capacity) + 0.4 * (fishery.fish_stock / fishery.carrying_capacity)) if (forest != null and fishery != null and forest.carrying_capacity > 0.0 and fishery.carrying_capacity > 0.0) else 0.0,
		"mine_local_seat": composition.has_local_on_committee("mine", main.npc) if composition != null else false,
		"all_savings_nonneg": (savings != null and savings.farm_savings >= 0.0 and savings.fishery_savings >= 0.0 and savings.forest_savings >= 0.0 and savings.mine_savings >= 0.0 and savings.hotel_savings >= 0.0),
		"local_committee_seats": seats,
		"fishery_rep_affection": composition.get_effective_affection("fishery", main.npc),
		"forest_rep_affection": composition.get_effective_affection("forest", main.npc),
		"mine_rep_affection": composition.get_effective_affection("mine", main.npc),
		"mayor_affection": composition.get_civic_effective_affection(main.npc),
		"investments_purchased": invest_n,
		"public_works_purchased": pw_n,
		"farm_savings": farm_sav,
		"soil_fertility": soil,
	}

func build_tab() -> void:
	var tab_container := main.get_node("VBoxContainer/TabContainer")
	var page := VBoxContainer.new()
	page.name = "Chapter"
	tab_container.add_child(page)
	main.chapter_title_label = Label.new()
	page.add_child(main.chapter_title_label)
	main.chapter_status_label = Label.new()
	page.add_child(main.chapter_status_label)
	main.chapter_description_label = Label.new()
	main.chapter_description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(main.chapter_description_label)
	main.chapter_primary_header = Label.new()
	main.chapter_primary_header.text = "Primary Objectives"
	page.add_child(main.chapter_primary_header)
	main.chapter_primary_label = Label.new()
	main.chapter_primary_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	page.add_child(main.chapter_primary_label)
	main.chapter_optional_header = Label.new()
	main.chapter_optional_header.text = "Optional Objectives"
	page.add_child(main.chapter_optional_header)
	main.chapter_optional_label = Label.new()
	main.chapter_optional_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	page.add_child(main.chapter_optional_label)
	main.chapter_warnings_header = Label.new()
	main.chapter_warnings_header.text = "Warnings"
	page.add_child(main.chapter_warnings_header)
	main.chapter_warnings_label = Label.new()
	main.chapter_warnings_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(main.chapter_warnings_label)
	main.chapter_outcome_label = Label.new()
	main.chapter_outcome_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(main.chapter_outcome_label)

func chapter_icon(status_str: String) -> String:
	match status_str:
		"complete": return "✓"
		"warning": return "⚠"
		"failed": return "✗"
		_: return "○"

func fmt_objective(obj: Dictionary) -> String:
	var icon: String = chapter_icon(String(obj.get("status", "incomplete")))
	var cur: float = float(obj.get("current", 0.0))
	var tgt: float = float(obj.get("target", 0.0))
	return "%s %s: %s / %s" % [icon, String(obj.get("label", "")), str(snapped(cur, 0.1)), str(snapped(tgt, 0.1))]

func refresh_tab() -> void:
	update_clock()
	var chapter = main.chapter
	if chapter == null or main.chapter_title_label == null:
		return
	var st: Dictionary = chapter.get_ui_state()
	main.chapter_title_label.text = String(st.get("title", ""))
	main.chapter_status_label.text = "Season %d / %d   (status: %s)" % [int(st.get("elapsed_seasons", 0)), int(st.get("deadline_seasons", 0)), String(st.get("status", ""))]
	main.chapter_description_label.text = String(st.get("description", ""))
	var p_lines: Array = []
	for obj in st.get("objectives", []):
		p_lines.append(fmt_objective(obj))
	main.chapter_primary_label.text = "\n".join(p_lines)
	var o_lines: Array = []
	for obj in st.get("optional", []):
		o_lines.append(fmt_objective(obj))
	main.chapter_optional_label.text = "\n".join(o_lines)
	var status_str: String = String(st.get("status", ""))
	var ended: bool = status_str != "" and status_str != "active" and status_str != "inactive"
	main.chapter_warnings_header.visible = not ended
	main.chapter_warnings_label.visible = not ended
	if not ended:
		var w: Array = st.get("warnings", [])
		if w.is_empty():
			main.chapter_warnings_label.text = "—"
		else:
			var wl: Array = []
			for s in w:
				wl.append("- " + String(s))
			main.chapter_warnings_label.text = "\n".join(wl)
	var msg: String = String(st.get("message", ""))
	if ended:
		var sum: Dictionary = st.get("outcome_summary", {})
		var lines: Array = []
		lines.append("Outcome Summary")
		lines.append("Outcome: %s" % String(sum.get("outcome", status_str)).capitalize())
		if msg != "":
			lines.append(msg)
		lines.append("Trust applied: %+0.1f" % float(sum.get("trust_delta_applied", 0.0)))
		lines.append("Stability checks at deadline: %d / %d" % [int(sum.get("stability_pass_count", 0)), int(sum.get("stability_total", 6))])
		if chapter.current_chapter_id == "farm_solvency":
			lines.append("Final farm savings: $%.2f" % float(sum.get("final_farm_savings", 0.0)))
			lines.append("Mayor visited: %s" % ("yes" if bool(sum.get("mayor_visited", false)) else "no"))
		elif chapter.current_chapter_id == "mine_reopening":
			lines.append("Mine reopened: %s" % ("yes" if bool(sum.get("mine_open", false)) else "no"))
			lines.append("Final legal progress: %.0f%%" % float(sum.get("final_repair_progress", 0.0)))
			var ceiling: float = float(sum.get("mine_ceiling", 0.0))
			if ceiling > 0.0:
				lines.append("Mine capacity permanently capped at %.0f" % ceiling)
		elif chapter.current_chapter_id == "hotel_resort":
			lines.append("Resort opened: %s" % ("yes" if bool(sum.get("hotel_active", false)) else "no"))
			lines.append("Final environment quality: %.2f" % float(sum.get("final_env_quality", 0.0)))
			var mult: float = float(sum.get("demand_multiplier", 0.0))
			if mult > 0.0:
				lines.append("Tourism demand permanently set to x%.2f" % mult)
		elif chapter.current_chapter_id == "town_charter":
			var charter_mult: float = float(sum.get("charter_income_multiplier", 1.0))
			if charter_mult != 1.0:
				lines.append("Town tax base permanently set to x%.2f" % charter_mult)
			if bool(sum.get("charter_reserve_wipe", false)):
				lines.append("Town reserve seized on revocation")
		else:
			lines.append("Seats restored: %d / %d" % [int(sum.get("seats_gained", 0)), int(sum.get("seats_required", 1))])
		lines.append("")
		lines.append("Final primary objectives:")
		for obj in st.get("objectives", []):
			lines.append("  " + fmt_objective(obj))
		main.chapter_outcome_label.text = "\n".join(lines)
	else:
		main.chapter_outcome_label.text = msg

func build_clock() -> void:
	var panel := main.get_node("VBoxContainer/ActionPanel")
	main.chapter_clock_label = Label.new()
	main.chapter_clock_label.name = "ChapterClockLabel"
	panel.add_child(main.chapter_clock_label)
	panel.move_child(main.chapter_clock_label, 0)
	update_clock()

func update_clock() -> void:
	var chapter = main.chapter
	if chapter == null or main.chapter_clock_label == null:
		return
	var st: Dictionary = chapter.get_ui_state()
	var status_str: String = String(st.get("status", ""))
	var ended: bool = status_str != "" and status_str != "active" and status_str != "inactive"
	var title: String = String(st.get("title", "Chapter"))
	if ended:
		var sum: Dictionary = st.get("outcome_summary", {})
		var outcome: String = String(sum.get("outcome", status_str)).capitalize()
		main.chapter_clock_label.text = "Chapter: %s — %s" % [title, outcome]
		main.chapter_clock_label.modulate = Color(0.7, 0.7, 0.7)
	else:
		var snap: Dictionary = chapter.last_snapshot
		var detail: String
		if chapter.current_chapter_id == "farm_solvency":
			detail = "debt: $%.2f" % float(snap.get("farm_savings", 0.0))
		elif chapter.current_chapter_id == "mine_reopening":
			if bool(snap.get("mine_open", false)):
				detail = "mine: OPEN"
			else:
				detail = "repair: %.0f%%" % float(snap.get("repair_progress", 0.0))
		elif chapter.current_chapter_id == "hotel_resort":
			if bool(snap.get("hotel_active", false)):
				detail = "resort: OPEN"
			else:
				detail = "construction: %.0f%%" % float(snap.get("hotel_construction", 0.0))
		elif chapter.current_chapter_id == "town_charter":
			detail = "trust: %.0f  debts: %s" % [float(snap.get("trust", 0.0)), ("cleared" if bool(snap.get("all_savings_nonneg", false)) else "OWED")]
		else:
			var seats: int = int(snap.get("local_committee_seats", 0)) - chapter.initial_local_committee_seats
			detail = "seats restored: %d / 1" % maxi(seats, 0)
		main.chapter_clock_label.text = "Chapter: %s — Season %d / %d  (%s)" % [title, int(st.get("elapsed_seasons", 0)), int(st.get("deadline_seasons", 0)), detail]
		main.chapter_clock_label.modulate = Color(1, 1, 1)
