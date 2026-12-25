class_name NpcTabUI
extends RefCounted

const NPC_CARD_SCENE = preload("res://scenes/NpcCard.tscn")

var main: Control
var directory_stack: VBoxContainer

# MVPv6 polish: visit btns are MenuButtons; popup lists eligible locals.
# Civic locals (Ruth/Bruce) are eligible for all sector scopes per their
# eligible_committees, so they appear in every sector menu.
var _menu_id_to_npc_id: Dictionary = {}

func setup(m: Control) -> void:
	main = m
	directory_stack = main.get_node("VBoxContainer/TabContainer/NPCs/NpcDirectoryScroll/NpcDirectoryStack") as VBoxContainer

func build_directory() -> void:
	if directory_stack == null:
		return
	refresh()

func scope_locals(scope: String) -> Array:
	var out: Array = []
	for n in main.npc.list_locals():
		var sector: String = String(n.get("sector_affiliation", ""))
		if scope == "civic":
			if sector == "civic":
				out.append(n)
		else:
			if sector == scope or sector == "civic":
				out.append(n)
	return out

func wire_visit_menus() -> void:
	main.visit_mayor_btn.get_popup().id_pressed.connect(on_visit_menu_id_pressed)
	main.visit_forest_rep_btn.get_popup().id_pressed.connect(on_visit_menu_id_pressed)
	main.visit_fishery_rep_btn.get_popup().id_pressed.connect(on_visit_menu_id_pressed)
	main.visit_mine_rep_btn.get_popup().id_pressed.connect(on_visit_menu_id_pressed)

func rebuild_visit_menu(menu_btn: MenuButton, scope: String) -> void:
	var popup: PopupMenu = menu_btn.get_popup()
	popup.clear()
	var ls: Array = scope_locals(scope)
	for n in ls:
		var npc_id: String = String(n.get("id", ""))
		var aff: float = float(n.get("affection", 0.0))
		var label: String = "%s   Aff %.1f/100" % [String(n.get("display_name", npc_id)), aff]
		var menu_id: int = hash(npc_id) & 0x7fffffff
		_menu_id_to_npc_id[menu_id] = npc_id
		popup.add_item(label, menu_id)
		var level: int = trait_reveal_level(aff)
		var tip: String = "+5 affection | costs 1 action"
		if level >= 2:
			tip = "%s | %s" % [String(n.get("policy_tendency", "")), tip]
		var item_idx: int = popup.get_item_count() - 1
		popup.set_item_tooltip(item_idx, tip)
	menu_btn.disabled = menu_btn.disabled or ls.is_empty()

func on_visit_menu_id_pressed(menu_id: int) -> void:
	if main.action_economy.is_week_complete() or main.action_economy.is_council_phase():
		return
	var npc_id: String = String(_menu_id_to_npc_id.get(menu_id, ""))
	if npc_id == "":
		return
	var affection_before: float = main.npc.get_affection(npc_id)
	main.npc.apply_visit(npc_id)
	main.chapter.record_event("visit", {"npc_id": npc_id})
	main.action_economy.advance()
	main._refresh_after_purchase()
	main._update_action_panel()
	refresh()
	main.committees_tab_ui.refresh()
	main.chapter_tab_ui.refresh_tab()
	main.dialogue_ui.on_visit(npc_id, affection_before)

func trait_reveal_level(aff: float) -> int:
	if aff >= 60.0:
		return 3
	if aff >= 40.0:
		return 2
	if aff >= 20.0:
		return 1
	return 0

func npc_line(n: Dictionary) -> String:
	var name: String = String(n.get("display_name", n.get("id", "?")))
	if String(n.get("npc_type", "")) == "caretaker":
		var traits: String = ", ".join(trait_names(n.get("traits", [])))
		return "  [Govt] %s — %s | Relationship unavailable | Traits: %s" % [name, n.get("policy_tendency", ""), traits]
	var aff: float = float(n.get("affection", 0.0))
	var level: int = trait_reveal_level(aff)
	var sector: String = String(n.get("sector_affiliation", ""))
	var line: String = "  [Local-%s] %s   Aff %s/100" % [sector, name, str(snapped(aff, 0.1))]
	if level >= 2:
		line += " | %s" % n.get("policy_tendency", "")
	if level >= 3:
		line += " | Traits: %s | APPOINTABLE" % ", ".join(trait_names(n.get("traits", [])))
	elif level >= 1:
		line += " | personality emerging"
	else:
		line += " | Trait: ???"
	var seat = n.get("current_seat_id", null)
	if seat != null:
		line += "  [seated: %s]" % seat
	return line

func trait_names(ids: Array) -> Array:
	var out: Array = []
	for t in ids:
		var disp: Dictionary = main.committee_traits.get_display(String(t))
		out.append(String(disp.get("display_name", t)))
	return out

func strict_sector_locals(sector: String) -> Array:
	var out: Array = []
	for n in main.npc.list_locals():
		if String(n.get("sector_affiliation", "")) == sector:
			out.append(n)
	return out

func refresh() -> void:
	if directory_stack == null:
		return
	for child in directory_stack.get_children():
		child.free()
	var sections: Array = [
		["Fishery Locals", strict_sector_locals("fishery")],
		["Forest Locals", strict_sector_locals("forest")],
		["Mine Locals", strict_sector_locals("mine")],
		["Civic Locals", strict_sector_locals("civic")],
		["Government Caretakers", main.npc.list_caretakers()],
	]
	for s in sections:
		var heading := Label.new()
		heading.text = String(s[0])
		heading.add_theme_font_size_override("font_size", 18)
		directory_stack.add_child(heading)
		var grid := GridContainer.new()
		grid.name = String(s[0]).replace(" ", "") + "Grid"
		grid.columns = 4
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 12)
		directory_stack.add_child(grid)
		for n in s[1]:
			var card = NPC_CARD_SCENE.instantiate()
			grid.add_child(card)
			card.setup(n, npc_line(n))
