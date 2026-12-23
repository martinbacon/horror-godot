class_name GameUI
extends CanvasLayer

## Owns every native Control overlay: start/pause/death screens, vitals,
## inventory slots, flashlight panel, prompt, subtitle, debug readout and the
## compact development panel. Writes are cached to avoid layout churn.

signal start_requested
signal host_requested
signal join_requested(code: String)
signal dev_generate_requested(seed_value: int)
signal dev_teleport_requested(room_id: String)
signal dev_validate_requested
signal dev_action_requested(action: String)

const C_BG := Color(0.016, 0.02, 0.024, 1.0)
const C_FG := Color(0.84, 0.816, 0.753, 1.0)
const C_FG_DIM := Color(0.588, 0.565, 0.502, 1.0)
const C_MUTED := Color(0.467, 0.447, 0.396, 1.0)
const C_ACCENT := Color(0.784, 0.651, 0.42, 1.0)
const C_ACCENT_HOT := Color(0.855, 0.722, 0.475, 1.0)
const C_RUST := Color(0.663, 0.396, 0.298, 1.0)
const C_LINE := Color(0.84, 0.816, 0.753, 0.2)
const C_DEBUG := Color(0.718, 0.894, 0.78, 1.0)
const START_COPY := "The safe house is quiet. The sealed door waits at the end of the hall."
const PAUSE_COPY := "The house can wait a little longer."

var mono_font: SystemFont
var title_font: SystemFont
var root_control: Control
var hud: Control
var overlay: Control
var overlay_kicker: Label
var overlay_copy: Label
var overlay_title: Label
var overlay_number: Label
var start_button: Button
var status_label: Label
var host_button: Button
var join_button: Button
var room_code_input: LineEdit
var network_status_label: Label
var overlay_footer: Label
var screen_fade: ColorRect
var low_health_vignette: ColorRect
var damage_vignette: ColorRect
var hp_fill: ProgressBar
var stamina_fill: ProgressBar
var hp_readout: Label
var stamina_readout: Label
var hp_vital: VBoxContainer
var stamina_vital: VBoxContainer
var flashlight_panel: PanelContainer
var flashlight_state: Label
var flashlight_charge: Label
var flashlight_meter: ProgressBar
var battery_count: Label
var item_slots: Array[Dictionary] = []
var item_signatures: Array[String] = []
var prompt_root: Control
var prompt_panel: Panel
var prompt_label: Label
var subtitle_label: Label
var debug_panel: PanelContainer
var debug_label: Label
var dev_panel: PanelContainer
var dev_seed_input: LineEdit
var dev_room_select: OptionButton
var dev_status_label: Label
var crosshair: Panel
var safehouse_label: Label
var spectator_label: Label
var ui_ready: bool = false
var started: bool = false
var debug_visible: bool = false
var debug_text: String = ""
var subtitle_time_left: float = 0.0
var prompt_text: String = ""
var spectator_text: String = ""
var safehouse_label_text: String = "01"
var network_status_text: String = ""
var last_hp_pct: int = -1
var last_hp_value: int = -1
var last_stamina_pct: int = -1
var last_stamina_value: int = -1
var last_exhausted: bool = false
var last_flashlight_on: bool = false
var last_flashlight_charge: int = -1
var last_flashlight_pct: int = -1
var last_battery_count: int = -1
var collapse_hud: bool = false

func _ready() -> void:
	layer = 10
	_build_fonts()
	_build_root()
	_build_hud()
	_build_overlay()
	_build_dev_panel()
	_build_fade()
	show_start_screen(false)
	status_label.text = "Preparing room..."
	start_button.disabled = true
	host_button.disabled = true
	join_button.disabled = true

func _process(delta: float) -> void:
	if subtitle_time_left > 0.0:
		subtitle_time_left -= delta
		if subtitle_time_left <= 0.0:
			hide_subtitle()

func _build_fonts() -> void:
	mono_font = SystemFont.new()
	mono_font.font_names = PackedStringArray(["Courier New", "Courier", "Menlo", "monospace"])
	title_font = SystemFont.new()
	title_font.font_names = PackedStringArray(["Arial Narrow", "Helvetica Neue", "Impact", "sans-serif"])

func _build_root() -> void:
	root_control = Control.new()
	root_control.name = "Root"
	root_control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_control)

func _label(text: String, size: int, color: Color, parent: Node, mono: bool = true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", mono_font if mono else title_font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l

func _panel_style(bg: Color, border: Color, border_width: int = 1, margin: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.border_width_left = border_width
	s.border_width_right = border_width
	s.border_width_top = border_width
	s.border_width_bottom = border_width
	s.content_margin_left = margin
	s.content_margin_right = margin
	s.content_margin_top = margin
	s.content_margin_bottom = margin
	return s

func _button_style(kind: String, state: String) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	match kind:
		"primary":
			var fill := C_ACCENT if state == "normal" else (C_ACCENT_HOT if state == "hover" else Color(0.7, 0.57, 0.36))
			if state == "disabled":
				fill = Color(0.0, 0.0, 0.0, 0.0)
			s.bg_color = fill
			s.border_color = C_ACCENT_HOT if state == "hover" else C_ACCENT
			s.border_width_left = 1; s.border_width_right = 1; s.border_width_top = 1; s.border_width_bottom = 1
			s.content_margin_left = 20; s.content_margin_right = 20; s.content_margin_top = 12; s.content_margin_bottom = 12
		_:
			var fill2 := Color(0.784, 0.651, 0.42, 0.16) if state == "hover" else Color(0.0, 0.0, 0.0, 0.0)
			s.bg_color = fill2
			s.border_color = C_ACCENT_HOT if state == "hover" else C_ACCENT
			s.border_width_left = 1; s.border_width_right = 1; s.border_width_top = 1; s.border_width_bottom = 1
			s.content_margin_left = 14; s.content_margin_right = 14; s.content_margin_top = 8; s.content_margin_bottom = 8
	return s

func _style_button(button: Button, kind: String, text_color: Color, size: int) -> void:
	button.add_theme_font_override("font", mono_font)
	button.add_theme_font_size_override("font_size", size)
	button.add_theme_color_override("font_color", text_color)
	button.add_theme_color_override("font_hover_color", text_color)
	button.add_theme_color_override("font_pressed_color", text_color)
	button.add_theme_color_override("font_disabled_color", Color(text_color.r, text_color.g, text_color.b, 0.45))
	for state in ["normal", "hover", "pressed", "disabled"]:
		button.add_theme_stylebox_override(state, _button_style(kind, state))
	button.focus_mode = Control.FOCUS_ALL

func _build_hud() -> void:
	hud = Control.new()
	hud.name = "HUD"
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_control.add_child(hud)

	low_health_vignette = ColorRect.new()
	low_health_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	low_health_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lh_mat := ShaderMaterial.new()
	lh_mat.shader = load("res://shaders/hud_vignette.gdshader")
	lh_mat.set_shader_parameter("vignette_color", Color(0.17, 0.035, 0.027, 1.0))
	lh_mat.set_shader_parameter("inner_radius", 0.34)
	lh_mat.set_shader_parameter("outer_radius", 0.86)
	lh_mat.set_shader_parameter("strength", 0.0)
	low_health_vignette.material = lh_mat
	hud.add_child(low_health_vignette)

	damage_vignette = ColorRect.new()
	damage_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	damage_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dmg_mat := ShaderMaterial.new()
	dmg_mat.shader = load("res://shaders/hud_vignette.gdshader")
	dmg_mat.set_shader_parameter("vignette_color", Color(0.38, 0.065, 0.04, 1.0))
	dmg_mat.set_shader_parameter("inner_radius", 0.22)
	dmg_mat.set_shader_parameter("outer_radius", 0.9)
	dmg_mat.set_shader_parameter("strength", 1.0)
	damage_vignette.material = dmg_mat
	damage_vignette.modulate.a = 0.0
	hud.add_child(damage_vignette)

	safehouse_label = _label("SAFE HOUSE 01", 10, C_FG_DIM, hud)
	safehouse_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	safehouse_label.anchor_left = 1.0; safehouse_label.anchor_right = 1.0; safehouse_label.anchor_top = 0.0; safehouse_label.anchor_bottom = 0.0
	safehouse_label.offset_left = -180; safehouse_label.offset_right = -18; safehouse_label.offset_top = 14; safehouse_label.offset_bottom = 32

	crosshair = Panel.new()
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.anchor_left = 0.5; crosshair.anchor_right = 0.5; crosshair.anchor_top = 0.5; crosshair.anchor_bottom = 0.5
	crosshair.offset_left = -2; crosshair.offset_right = 2; crosshair.offset_top = -2; crosshair.offset_bottom = 2
	_style_crosshair(false)
	hud.add_child(crosshair)

	prompt_root = Control.new()
	prompt_root.name = "Prompt"
	prompt_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_root.anchor_left = 0.5; prompt_root.anchor_right = 0.5; prompt_root.anchor_top = 0.5; prompt_root.anchor_bottom = 0.5
	prompt_root.offset_left = -230; prompt_root.offset_right = 230; prompt_root.offset_top = 31; prompt_root.offset_bottom = 63
	prompt_root.visible = false
	hud.add_child(prompt_root)
	prompt_panel = Panel.new()
	prompt_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.012, 0.02, 0.02, 0.68), Color(0.784, 0.651, 0.42, 0.45), 0))
	prompt_root.add_child(prompt_panel)
	prompt_label = _label("", 12, C_FG, prompt_panel)
	prompt_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	subtitle_label = _label("", 14, Color(0.85, 0.824, 0.76, 1.0), hud)
	subtitle_label.anchor_left = 0.5; subtitle_label.anchor_right = 0.5; subtitle_label.anchor_top = 1.0; subtitle_label.anchor_bottom = 1.0
	subtitle_label.offset_left = -380; subtitle_label.offset_right = 380; subtitle_label.offset_top = -132; subtitle_label.offset_bottom = -96
	subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle_label.add_theme_stylebox_override("normal", _panel_style(Color(0.008, 0.016, 0.016, 0.72), Color(0, 0, 0, 0), 0, 8))
	subtitle_label.visible = false

	var vitals_box := VBoxContainer.new()
	vitals_box.anchor_left = 0.0; vitals_box.anchor_right = 0.0; vitals_box.anchor_top = 1.0; vitals_box.anchor_bottom = 1.0
	vitals_box.offset_left = 18; vitals_box.offset_right = 196; vitals_box.offset_top = -82; vitals_box.offset_bottom = -18
	vitals_box.add_theme_constant_override("separation", 8)
	vitals_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(vitals_box)
	hp_vital = _make_vital_row("VITALS", "100", Color(0.604, 0.294, 0.239), vitals_box)
	hp_readout = hp_vital.get_meta("value") as Label
	hp_fill = hp_vital.get_meta("bar") as ProgressBar
	stamina_vital = _make_vital_row("STAMINA", "100", Color(0.698, 0.604, 0.388), vitals_box)
	stamina_readout = stamina_vital.get_meta("value") as Label
	stamina_fill = stamina_vital.get_meta("bar") as ProgressBar

	var inv_box := HBoxContainer.new()
	inv_box.anchor_left = 0.5; inv_box.anchor_right = 0.5; inv_box.anchor_top = 1.0; inv_box.anchor_bottom = 1.0
	inv_box.offset_left = -130; inv_box.offset_right = 130; inv_box.offset_top = -82; inv_box.offset_bottom = -16
	inv_box.alignment = BoxContainer.ALIGNMENT_CENTER
	inv_box.add_theme_constant_override("separation", 6)
	inv_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(inv_box)
	for i in range(GameConfig.INVENTORY_SLOTS):
		inv_box.add_child(_make_inventory_slot(i))

	flashlight_panel = PanelContainer.new()
	flashlight_panel.anchor_left = 1.0; flashlight_panel.anchor_right = 1.0; flashlight_panel.anchor_top = 1.0; flashlight_panel.anchor_bottom = 1.0
	flashlight_panel.offset_left = -170; flashlight_panel.offset_right = -18; flashlight_panel.offset_top = -100; flashlight_panel.offset_bottom = -18
	flashlight_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.012, 0.02, 0.02, 0.72), Color(0.84, 0.816, 0.753, 0.22), 1, 8))
	flashlight_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(flashlight_panel)
	var fl_box := VBoxContainer.new()
	fl_box.add_theme_constant_override("separation", 4)
	flashlight_panel.add_child(fl_box)
	var fl_head := HBoxContainer.new()
	fl_box.add_child(fl_head)
	var fl_key := _label("F", 9, C_ACCENT_HOT, fl_head)
	var fl_title := _label("FLASHLIGHT", 8, C_FG_DIM, fl_head)
	fl_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flashlight_state = _label("OFF", 9, C_MUTED, fl_head)
	var fl_row1 := HBoxContainer.new()
	fl_box.add_child(fl_row1)
	var fl_bat_label := _label("BATTERY", 8, C_FG_DIM, fl_row1)
	fl_bat_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flashlight_charge = _label("100%", 10, C_FG, fl_row1)
	flashlight_meter = _make_progress(C_ACCENT, Color(0.004, 0.008, 0.008, 0.68), Color(0.84, 0.816, 0.753, 0.26))
	fl_box.add_child(flashlight_meter)
	var fl_row2 := HBoxContainer.new()
	fl_box.add_child(fl_row2)
	var fl_spares := _label("SPARES", 8, C_FG_DIM, fl_row2)
	fl_spares.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	battery_count = _label("0", 10, C_FG, fl_row2)

	spectator_label = _label("", 11, C_ACCENT_HOT, hud)
	spectator_label.anchor_left = 0.5; spectator_label.anchor_right = 0.5; spectator_label.anchor_top = 1.0; spectator_label.anchor_bottom = 1.0
	spectator_label.offset_left = -220; spectator_label.offset_right = 220; spectator_label.offset_top = -72; spectator_label.offset_bottom = -40
	spectator_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	spectator_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	spectator_label.add_theme_stylebox_override("normal", _panel_style(Color(0.012, 0.02, 0.02, 0.72), Color(0.784, 0.651, 0.42, 0.4), 1, 8))
	spectator_label.visible = false

	debug_panel = PanelContainer.new()
	debug_panel.anchor_left = 0.0; debug_panel.anchor_top = 0.0; debug_panel.anchor_right = 0.0; debug_panel.anchor_bottom = 0.0
	debug_panel.offset_left = 16; debug_panel.offset_top = 16; debug_panel.offset_right = 470; debug_panel.offset_bottom = 230
	debug_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.008, 0.02, 0.016, 0.72), Color(0.51, 0.863, 0.627, 0.65), 0, 8))
	debug_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	debug_panel.visible = false
	hud.add_child(debug_panel)
	debug_label = _label("", 11, C_DEBUG, debug_panel)
	debug_label.autowrap_mode = TextServer.AUTOWRAP_OFF

	hud.visible = false

func _style_crosshair(active: bool) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0, 0, 0, 0) if active else Color(0.902, 0.878, 0.816, 0.55)
	s.border_color = C_ACCENT if active else Color(0.902, 0.878, 0.816, 0.72)
	s.border_width_left = 1; s.border_width_right = 1; s.border_width_top = 1; s.border_width_bottom = 1
	s.set_corner_radius_all(0)
	crosshair.add_theme_stylebox_override("panel", s)
	var half := 7 if active else 2
	crosshair.offset_left = -half; crosshair.offset_right = half; crosshair.offset_top = -half; crosshair.offset_bottom = half

func _make_progress(fill_color: Color, bg_color: Color, border_color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = 100.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 5)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = bg_color
	bg.border_color = border_color
	bg.border_width_left = 1; bg.border_width_right = 1; bg.border_width_top = 1; bg.border_width_bottom = 1
	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_color
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	return bar

func _make_vital_row(title: String, value_text: String, fill_color: Color, parent: Node) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	parent.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	var title_l := _label(title, 9, C_FG_DIM, head)
	title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var value_l := _label(value_text, 10, C_FG, head)
	var bar := _make_progress(fill_color, Color(0.004, 0.008, 0.008, 0.68), Color(0.84, 0.816, 0.753, 0.26))
	box.add_child(bar)
	box.set_meta("value", value_l)
	box.set_meta("bar", bar)
	return box

func _make_inventory_slot(index: int) -> Panel:
	var panel := Panel.new()
	panel.custom_minimum_size = Vector2(58, 62)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.012, 0.02, 0.02, 0.76), Color(0.84, 0.816, 0.753, 0.25), 1))
	var key := _label(str(index + 1), 8, C_MUTED, panel)
	key.offset_left = 4; key.offset_top = 3; key.offset_right = 18; key.offset_bottom = 16
	var name_l := _label("EMPTY", 7, C_MUTED, panel)
	name_l.anchor_left = 0.0; name_l.anchor_right = 1.0; name_l.anchor_top = 0.5; name_l.anchor_bottom = 0.5
	name_l.offset_left = 0; name_l.offset_right = 0; name_l.offset_top = 6; name_l.offset_bottom = 20
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var count := _label("", 9, C_FG, panel)
	count.anchor_left = 1.0; count.anchor_right = 1.0; count.anchor_top = 1.0; count.anchor_bottom = 1.0
	count.offset_left = -30; count.offset_right = -4; count.offset_top = -18; count.offset_bottom = -3
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	item_slots.append({"panel": panel, "name": name_l, "count": count})
	item_signatures.append("")
	return panel

func _build_overlay() -> void:
	overlay = Control.new()
	overlay.name = "Overlay"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	root_control.add_child(overlay)
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.018, 0.022, 0.024, 0.965)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(bg)

	var panel_margin := MarginContainer.new()
	panel_margin.anchor_left = 0.5; panel_margin.anchor_right = 0.5; panel_margin.anchor_top = 0.5; panel_margin.anchor_bottom = 0.5
	panel_margin.offset_left = -350; panel_margin.offset_right = 350; panel_margin.offset_top = -330; panel_margin.offset_bottom = 300
	overlay.add_child(panel_margin)
	var content_margin := MarginContainer.new()
	content_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_margin.add_theme_constant_override("margin_left", 38)
	content_margin.add_theme_constant_override("margin_right", 20)
	content_margin.add_theme_constant_override("margin_top", 10)
	content_margin.add_theme_constant_override("margin_bottom", 10)
	panel_margin.add_child(content_margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	content_margin.add_child(box)

	overlay_kicker = _label("RESIDENCE // SAFE HOUSE", 11, C_FG_DIM, box)
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 16)
	box.add_child(title_row)
	overlay_title = _label("SAFE HOUSE", 72, Color(0.867, 0.839, 0.776), title_row, false)
	overlay_title.add_theme_color_override("font_shadow_color", Color(0.66, 0.26, 0.16, 0.4))
	overlay_title.add_theme_constant_override("shadow_offset_x", 3)
	overlay_title.add_theme_constant_override("shadow_offset_y", 2)
	overlay_number = _label("01", 72, C_RUST, title_row, false)
	overlay_copy = _label(START_COPY, 14, Color(0.718, 0.69, 0.627), box)
	overlay_copy.max_lines_visible = 3
	overlay_copy.custom_minimum_size = Vector2(480, 0)
	overlay_copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	overlay_copy.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

	var controls := GridContainer.new()
	controls.columns = 2
	controls.add_theme_constant_override("h_separation", 26)
	controls.add_theme_constant_override("v_separation", 6)
	box.add_child(controls)
	for pair in [
		["W A S D", "Move"], ["Mouse", "Look"], ["Shift", "Sprint"], ["Space", "Jump"],
		["E", "Interact"], ["F", "Flashlight / battery"], ["F3", "Debug"], ["Esc", "Pause"],
	]:
		var row := HBoxContainer.new()
		row.custom_minimum_size = Vector2(230, 22)
		row.add_theme_constant_override("separation", 8)
		controls.add_child(row)
		var key_l := _label(str(pair[0]), 10, Color(0.808, 0.78, 0.714), row)
		key_l.custom_minimum_size = Vector2(70, 0)
		var act_l := _label(str(pair[1]), 10, C_FG_DIM, row)

	start_button = Button.new()
	start_button.text = "LOADING..."
	start_button.disabled = true
	start_button.custom_minimum_size = Vector2(264, 46)
	start_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_style_button(start_button, "primary", Color(0.039, 0.047, 0.043), 12)
	start_button.pressed.connect(func(): start_requested.emit())
	box.add_child(start_button)
	status_label = _label("Preparing room...", 11, Color(0.443, 0.424, 0.38), box)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var net_title := _label("MULTIPLAYER // ENET LAN", 9, C_FG_DIM, box)
	var net_row := HBoxContainer.new()
	net_row.add_theme_constant_override("separation", 8)
	box.add_child(net_row)
	room_code_input = LineEdit.new()
	room_code_input.placeholder_text = "CODE"
	room_code_input.max_length = 4
	room_code_input.custom_minimum_size = Vector2(106, 34)
	room_code_input.add_theme_font_override("font", mono_font)
	room_code_input.add_theme_font_size_override("font_size", 12)
	room_code_input.add_theme_color_override("font_color", C_FG)
	room_code_input.add_theme_color_override("font_placeholder_color", C_MUTED)
	room_code_input.add_theme_stylebox_override("normal", _panel_style(Color(0.012, 0.02, 0.02, 0.76), Color(0.84, 0.816, 0.753, 0.28), 1, 6))
	room_code_input.add_theme_stylebox_override("focus", _panel_style(Color(0.012, 0.02, 0.02, 0.76), C_ACCENT, 1, 6))
	net_row.add_child(room_code_input)
	host_button = Button.new()
	host_button.text = "HOST"
	host_button.disabled = true
	_style_button(host_button, "mini", C_ACCENT_HOT, 10)
	host_button.pressed.connect(func(): host_requested.emit())
	net_row.add_child(host_button)
	join_button = Button.new()
	join_button.text = "JOIN"
	join_button.disabled = true
	_style_button(join_button, "mini", C_ACCENT_HOT, 10)
	join_button.pressed.connect(func(): join_requested.emit(room_code_input.text))
	net_row.add_child(join_button)
	network_status_label = _label("Solo mode. Host a room or join by code.", 10, C_FG_DIM, box)
	network_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	overlay_footer = _label("HEADPHONES RECOMMENDED", 10, Color(0.62, 0.596, 0.54, 0.55), overlay)
	overlay_footer.anchor_left = 0.5; overlay_footer.anchor_right = 0.5; overlay_footer.anchor_top = 1.0; overlay_footer.anchor_bottom = 1.0
	overlay_footer.offset_left = -220; overlay_footer.offset_right = 220; overlay_footer.offset_top = -38; overlay_footer.offset_bottom = -20
	overlay_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _build_dev_panel() -> void:
	dev_panel = PanelContainer.new()
	dev_panel.anchor_left = 1.0; dev_panel.anchor_right = 1.0; dev_panel.anchor_top = 0.0; dev_panel.anchor_bottom = 0.0
	dev_panel.offset_left = -360; dev_panel.offset_right = -16; dev_panel.offset_top = 16; dev_panel.offset_bottom = 286
	dev_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.03, 0.036, 0.04, 0.96), Color(0.84, 0.816, 0.753, 0.2), 1, 10))
	dev_panel.visible = false
	add_child(dev_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	dev_panel.add_child(box)
	var title := _label("ENVIRONMENT QA / DEV", 11, C_ACCENT, box)
	var seed_row := HBoxContainer.new()
	seed_row.add_theme_constant_override("separation", 6)
	box.add_child(seed_row)
	_label("SEED", 10, C_FG_DIM, seed_row)
	dev_seed_input = LineEdit.new()
	dev_seed_input.text = "12345"
	dev_seed_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dev_seed_input.add_theme_font_override("font", mono_font)
	dev_seed_input.add_theme_font_size_override("font_size", 11)
	dev_seed_input.add_theme_color_override("font_color", C_FG)
	dev_seed_input.add_theme_stylebox_override("normal", _panel_style(Color(0.02, 0.024, 0.026), Color(0.84, 0.816, 0.753, 0.28), 1, 4))
	seed_row.add_child(dev_seed_input)
	var gen_btn := Button.new()
	gen_btn.text = "GENERATE"
	_style_button(gen_btn, "mini", C_ACCENT_HOT, 9)
	gen_btn.pressed.connect(func():
		var value := int(dev_seed_input.text) if dev_seed_input.text.is_valid_int() else 12345
		dev_generate_requested.emit(value)
	)
	seed_row.add_child(gen_btn)
	var room_row := HBoxContainer.new()
	room_row.add_theme_constant_override("separation", 6)
	box.add_child(room_row)
	dev_room_select = OptionButton.new()
	dev_room_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dev_room_select.add_theme_font_override("font", mono_font)
	dev_room_select.add_theme_font_size_override("font_size", 10)
	room_row.add_child(dev_room_select)
	var tp_btn := Button.new()
	tp_btn.text = "TELEPORT"
	_style_button(tp_btn, "mini", C_ACCENT_HOT, 9)
	tp_btn.pressed.connect(func():
		if dev_room_select.selected >= 0:
			dev_teleport_requested.emit(dev_room_select.get_item_text(dev_room_select.selected))
	)
	room_row.add_child(tp_btn)
	var val_btn := Button.new()
	val_btn.text = "VALIDATE NAV"
	_style_button(val_btn, "mini", C_ACCENT_HOT, 9)
	val_btn.pressed.connect(func(): dev_validate_requested.emit())
	box.add_child(val_btn)
	var qa_row := HBoxContainer.new()
	qa_row.add_theme_constant_override("separation", 6)
	box.add_child(qa_row)
	for pair in [["GRANT KEY", "key"], ["UNLOCK EXIT", "unlock"], ["TO EXIT", "to_exit"]]:
		var qa_btn := Button.new()
		qa_btn.text = str(pair[0])
		qa_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_button(qa_btn, "mini", C_ACCENT_HOT, 9)
		var action_id := str(pair[1])
		qa_btn.pressed.connect(func(): dev_action_requested.emit(action_id))
		qa_row.add_child(qa_btn)
	dev_status_label = _label("Seed-based generation / room teleport / validation.", 10, C_FG_DIM, box)
	dev_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _build_fade() -> void:
	screen_fade = ColorRect.new()
	screen_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen_fade.color = Color(0, 0, 0, 1)
	screen_fade.modulate.a = 0.0
	screen_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_control.add_child(screen_fade)

func set_loading_progress(done: int, total: int) -> void:
	if ui_ready:
		return
	status_label.text = "Preparing room... %d/%d" % [done, total]

func set_ready() -> void:
	ui_ready = true
	overlay.visible = true
	start_button.disabled = false
	start_button.text = "ENTER SAFE HOUSE"
	host_button.disabled = false
	join_button.disabled = false
	status_label.text = "Click to lock the cursor and begin."

func set_safehouse_number(number: int) -> void:
	safehouse_label_text = "%02d" % maxi(1, int(floor(float(number))))
	safehouse_label.text = "SAFE HOUSE %s" % safehouse_label_text
	overlay_number.text = safehouse_label_text

func flash_transition() -> void:
	var tw := create_tween()
	tw.tween_property(screen_fade, "modulate:a", 1.0, 0.28)
	tw.tween_interval(0.08)
	tw.tween_property(screen_fade, "modulate:a", 0.0, 0.42)

func set_network_status(text: String) -> void:
	if text == network_status_text:
		return
	network_status_text = text
	network_status_label.text = text

func set_spectating(text: String) -> void:
	if text.is_empty():
		collapse_hud = false
		spectator_label.visible = false
		spectator_text = ""
		_update_hud_collapse()
		hud.visible = started and overlay.visible == false
		return
	collapse_hud = true
	spectator_label.visible = true
	if text != spectator_text:
		spectator_text = text
		spectator_label.text = text
	_update_hud_collapse()
	hud.visible = started and overlay.visible == false

func show_start_screen(show_overlay: bool = true) -> void:
	overlay_kicker.text = "RESIDENCE // SAFE HOUSE %s" % safehouse_label_text
	overlay_copy.text = START_COPY
	start_button.text = "ENTER SAFE HOUSE"
	start_button.disabled = not ui_ready
	status_label.text = "Click to lock the cursor and begin." if ui_ready else "Preparing room..."
	hud.visible = false
	if show_overlay:
		overlay.visible = true

func show_pause_screen() -> void:
	overlay_kicker.text = "SAFE HOUSE %s // CURSOR RELEASED" % safehouse_label_text
	overlay_copy.text = PAUSE_COPY
	start_button.text = "RETURN TO SAFE HOUSE"
	start_button.disabled = not ui_ready
	status_label.text = "The house is still waiting."
	hud.visible = false
	overlay.visible = true

func show_death_screen() -> void:
	overlay_kicker.text = "SAFE HOUSE %s // VITAL SIGNS LOST" % safehouse_label_text
	overlay_copy.text = "The room has taken you. The signal is still running."
	start_button.text = "RESTART SAFE HOUSE %s" % safehouse_label_text
	start_button.disabled = not ui_ready
	status_label.text = "Click to return to the entrance."
	hud.visible = false
	overlay.visible = true

func hide_overlay() -> void:
	overlay.visible = false
	started = true
	hud.visible = true
	_update_hud_collapse()

func _update_hud_collapse() -> void:
	if collapse_hud:
		spectator_label.visible = true
		for child in hud.get_children():
			if child == spectator_label or child == low_health_vignette or child == damage_vignette or child == safehouse_label or child == subtitle_label or child == debug_panel:
				continue
			if child is Control:
				(child as Control).visible = false
		crosshair.visible = false
		prompt_root.visible = false
	else:
		for child in hud.get_children():
			if child is Control:
				(child as Control).visible = true
		spectator_label.visible = false
		debug_panel.visible = debug_visible
		subtitle_label.visible = subtitle_time_left > 0.0
		prompt_root.visible = not prompt_text.is_empty()
		crosshair.visible = true

func update_vitals(hp: float, max_hp: float, stamina: float, max_stamina: float, exhausted: bool) -> void:
	var hp_pct := int(round(clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0) * 100.0))
	var hp_val := int(round(hp))
	if hp_pct != last_hp_pct or hp_val != last_hp_value:
		last_hp_pct = hp_pct
		last_hp_value = hp_val
		hp_fill.value = hp_pct
		hp_readout.text = str(hp_val)
		hp_readout.add_theme_color_override("font_color", Color(0.792, 0.478, 0.392) if hp_pct <= 35 else C_FG)
		var mat := low_health_vignette.material as ShaderMaterial
		mat.set_shader_parameter("strength", ((35 - hp_pct) / 35.0) * 0.55 if hp_pct < 35 else 0.0)
	var st_pct := int(round(clampf(stamina / maxf(max_stamina, 1.0), 0.0, 1.0) * 100.0))
	var st_val := int(round(stamina))
	if st_pct != last_stamina_pct or st_val != last_stamina_value:
		last_stamina_pct = st_pct
		last_stamina_value = st_val
		stamina_fill.value = st_pct
		stamina_readout.text = str(st_val)
	if exhausted != last_exhausted:
		last_exhausted = exhausted
		stamina_readout.add_theme_color_override("font_color", Color(0.733, 0.576, 0.408) if exhausted else C_FG)

func update_flashlight(enabled: bool, battery: float, max_battery: float, low_threshold: float, spare_batteries: int) -> void:
	if enabled != last_flashlight_on:
		last_flashlight_on = enabled
		flashlight_state.text = "ON" if enabled else "OFF"
		flashlight_state.add_theme_color_override("font_color", C_ACCENT_HOT if enabled else C_MUTED)
		flashlight_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.012, 0.02, 0.02, 0.72), Color(0.784, 0.651, 0.42, 0.55) if enabled else Color(0.84, 0.816, 0.753, 0.22), 1, 8))
	var charge := int(round(maxf(0.0, battery)))
	var pct := int(round(clampf(battery / maxf(max_battery, 1.0), 0.0, 1.0) * 100.0))
	if charge != last_flashlight_charge:
		last_flashlight_charge = charge
		flashlight_charge.text = "%d%%" % charge
		flashlight_charge.add_theme_color_override("font_color", Color(0.816, 0.522, 0.408) if charge <= low_threshold else C_FG)
	if pct != last_flashlight_pct:
		last_flashlight_pct = pct
		flashlight_meter.value = pct
	if spare_batteries != last_battery_count:
		last_battery_count = spare_batteries
		battery_count.text = str(spare_batteries)

func update_inventory(slots: Array[Dictionary]) -> void:
	for i in range(item_slots.size()):
		var slot: Dictionary = slots[i] if i < slots.size() else {"item_id": "", "count": 0}
		var item_id := str(slot.get("item_id", ""))
		var count := int(slot.get("count", 0)) if not item_id.is_empty() else 0
		var signature := "%s:%d" % [item_id, count] if not item_id.is_empty() else "empty"
		if signature == item_signatures[i]:
			continue
		item_signatures[i] = signature
		var entry: Dictionary = item_slots[i]
		var panel: Panel = entry["panel"]
		var name_l: Label = entry["name"]
		var count_l: Label = entry["count"]
		panel.modulate.a = 0.38 if item_id.is_empty() else 1.0
		if item_id.is_empty():
			name_l.text = "EMPTY"
			count_l.text = ""
		else:
			name_l.text = str(Inventory.ITEM_LABELS.get(item_id, item_id.to_upper()))
			name_l.add_theme_color_override("font_color", C_FG_DIM)
			count_l.text = "x%d" % count

func pulse_damage() -> void:
	damage_vignette.modulate.a = 0.92
	var tw := create_tween()
	tw.tween_property(damage_vignette, "modulate:a", 0.0, 0.34)

func set_prompt(verb: String) -> void:
	var value := verb
	if value == prompt_text:
		return
	prompt_text = value
	_style_crosshair(not value.is_empty())
	if value.is_empty():
		prompt_root.visible = false
		return
	prompt_label.text = "E   %s" % value
	prompt_root.visible = true

func show_subtitle(text: String, duration_ms: float) -> void:
	subtitle_label.text = text
	subtitle_label.visible = true
	subtitle_label.modulate.a = 1.0
	subtitle_time_left = duration_ms / 1000.0

func hide_subtitle() -> void:
	subtitle_time_left = 0.0
	if subtitle_label != null:
		subtitle_label.visible = false

func set_debug_visible(visible: bool) -> void:
	debug_visible = visible
	debug_panel.visible = visible and not collapse_hud
	if visible:
		debug_label.text = debug_text

func update_debug_text(text: String) -> void:
	if text == debug_text:
		return
	debug_text = text
	if debug_visible:
		debug_label.text = text

func set_dev_visible(visible: bool) -> void:
	dev_panel.visible = visible

func toggle_dev_panel() -> bool:
	dev_panel.visible = not dev_panel.visible
	return dev_panel.visible

func update_dev_rooms(rooms: Array[Dictionary]) -> void:
	dev_room_select.clear()
	for room in rooms:
		dev_room_select.add_item(str(room["id"]))

func set_dev_status(text: String) -> void:
	dev_status_label.text = text

func show_dev_panel_visible(visible: bool) -> void:
	dev_panel.visible = visible

func get_room_code() -> String:
	return room_code_input.text

func dispose() -> void:
	pass