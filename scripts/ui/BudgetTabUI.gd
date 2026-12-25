class_name BudgetTabUI
extends RefCounted

var main: Control

func setup(m: Control) -> void:
	main = m

func update_slider_labels() -> void:
	main.cropintensity_label.text = "Crop Intensity: " + str(snapped(main.cropintensity_slider.value, .05))
	main.fertilizer_label.text = "Fertilizer Intensity: " + str(snapped(main.fertilizer_slider.value, .05))
	main.specialty_share_label.text = "Specialty Share: " + str(snapped(main.specialty_share_slider.value, 0.05))
	var mine_open: bool = main.mine.is_open
	var tourism_phase: bool = main._tourism_phase_active()
	var legal_visible: bool = (not mine_open) or tourism_phase
	main.legal_share_label.visible  = legal_visible
	main.legal_share_slider.visible = legal_visible
	var surplus_known: bool = main.pending.has("pol_result")
	var surplus: float = main.pending["pol_result"]["surplus"] if surplus_known else 0.0
	main.enf_share_label.text = "Surplus -> Enforcement: %s (%d%%)" % [UiFormat.fmt_share_dollars(main.enf_share_slider.value, surplus, surplus_known), int(round(main.enf_share_slider.value * 100.0))]
	main.maint_share_label.text = "Surplus -> Maintenance: %s (%d%%)" % [UiFormat.fmt_share_dollars(main.maint_share_slider.value, surplus, surplus_known), int(round(main.maint_share_slider.value * 100.0))]
	var legal_prefix: String = "Surplus -> Tourism Budget: " if tourism_phase else "Surplus -> Legal: "
	main.legal_share_label.text = legal_prefix + ("%s (%d%%)" % [UiFormat.fmt_share_dollars(main.legal_share_slider.value, surplus, surplus_known), int(round(main.legal_share_slider.value * 100.0))])
	main.reserve_share_label.text = "Surplus -> Reserve: %s (%d%%)" % [UiFormat.fmt_share_dollars(main.reserve_share_slider.value, surplus, surplus_known), int(round(main.reserve_share_slider.value * 100.0))]

func legal_active() -> bool:
	return (not main.mine.is_open) or main._tourism_phase_active()

func on_fertilizer_slider_value_changed(_value: float) -> void:
	update_slider_labels()

func on_crop_intensity_slider_value_changed(_value: float) -> void:
	update_slider_labels()

func on_specialty_share_slider_value_changed(_value: float) -> void:
	update_slider_labels()

func on_enf_share_slider_value_changed(_value: float) -> void:
	var legal_val: float = main.legal_share_slider.value if legal_active() else 0.0
	var others: float = main.maint_share_slider.value + legal_val + main.reserve_share_slider.value
	main.enf_share_slider.value = minf(main.enf_share_slider.value, maxf(0.0, 1.0 - others))
	update_slider_labels()

func on_maint_share_slider_value_changed(_value: float) -> void:
	var legal_val: float = main.legal_share_slider.value if legal_active() else 0.0
	var others: float = main.enf_share_slider.value + legal_val + main.reserve_share_slider.value
	main.maint_share_slider.value = minf(main.maint_share_slider.value, maxf(0.0, 1.0 - others))
	update_slider_labels()

func on_legal_share_slider_value_changed(_value: float) -> void:
	var others: float = main.enf_share_slider.value + main.maint_share_slider.value + main.reserve_share_slider.value
	main.legal_share_slider.value = minf(main.legal_share_slider.value, maxf(0.0, 1.0 - others))
	update_slider_labels()

func on_reserve_share_slider_value_changed(_value: float) -> void:
	var legal_val: float = main.legal_share_slider.value if legal_active() else 0.0
	var others: float = main.enf_share_slider.value + main.maint_share_slider.value + legal_val
	main.reserve_share_slider.value = minf(main.reserve_share_slider.value, maxf(0.0, 1.0 - others))
	update_slider_labels()
