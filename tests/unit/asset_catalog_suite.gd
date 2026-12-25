extends RefCounted

const AssetCatalogScript = preload("res://scripts/ui/AssetCatalog.gd")
const NPCModelScript = preload("res://scripts/NPCModel.gd")
const DIALOGUE_BOX_SCENE = preload("res://scenes/DialogueBox.tscn")


func run(h) -> Dictionary:
	h.begin("asset_catalog")
	var npc_model = NPCModelScript.new()
	h.assert_eq("approved roster has 18 NPCs", 18, npc_model.npcs.size())
	for npc_id in npc_model.npcs:
		var portrait: Texture2D = AssetCatalogScript.get_portrait(String(npc_id))
		h.assert_true("portrait fallback loads for " + String(npc_id), portrait is Texture2D)
	h.assert_true("unknown portrait uses fallback", AssetCatalogScript.get_portrait("not_a_real_npc") is Texture2D)
	for expression in AssetCatalogScript.PORTRAIT_EXPRESSIONS:
		h.assert_true("portrait expression fallback loads: " + String(expression), AssetCatalogScript.get_portrait("not_a_real_npc", String(expression)) is Texture2D)
	h.assert_eq("invalid portrait expression falls back to neutral",
		AssetCatalogScript.get_portrait("not_a_real_npc"),
		AssetCatalogScript.get_portrait("not_a_real_npc", "surprised"))
	for context_id in ["global", "farm", "fishery", "forest", "mine", "town", "tourism"]:
		for tier in AssetCatalogScript.BACKGROUND_TIERS:
			h.assert_true("background fallback loads: %s/%s" % [context_id, tier],
				AssetCatalogScript.get_background(context_id, String(tier)) is Texture2D)
	h.assert_true("missing contextual background uses fallback", AssetCatalogScript.get_background("chapter_missing") is Texture2D)
	h.assert_eq("invalid background tier falls back to recovering",
		AssetCatalogScript.get_background("global", "recovering"),
		AssetCatalogScript.get_background("global", "ruined"))

	var dialogue_box = DIALOGUE_BOX_SCENE.instantiate()
	h.assert_true("dialogue scaffold has portrait", dialogue_box.get_node_or_null("MarginContainer/HBoxContainer/PortraitFrame/Portrait") != null)
	h.assert_true("dialogue scaffold has text", dialogue_box.get_node_or_null("MarginContainer/HBoxContainer/Content/DialogueText") != null)
	h.assert_true("dialogue scaffold has continue button", dialogue_box.get_node_or_null("MarginContainer/HBoxContainer/Content/ButtonRow/ContinueButton") != null)
	dialogue_box.free()
	return h.end()
