class_name NpcCard
extends PanelContainer

const AssetCatalogScript = preload("res://scripts/ui/AssetCatalog.gd")

@onready var portrait: TextureRect = $MarginContainer/VBoxContainer/Portrait
@onready var name_label: Label = $MarginContainer/VBoxContainer/NameLabel
@onready var affection_bar: ProgressBar = $MarginContainer/VBoxContainer/AffectionBar
@onready var details_label: Label = $MarginContainer/VBoxContainer/DetailsLabel


func setup(npc: Dictionary, details: String = "") -> void:
	var npc_id: String = String(npc.get("id", ""))
	portrait.texture = AssetCatalogScript.get_portrait(npc_id)
	name_label.text = String(npc.get("display_name", npc_id))
	var affection_enabled: bool = bool(npc.get("affection_enabled", false))
	affection_bar.visible = affection_enabled
	if affection_enabled:
		affection_bar.value = clampf(float(npc.get("affection", 0.0)), 0.0, 100.0)
	details_label.text = details
