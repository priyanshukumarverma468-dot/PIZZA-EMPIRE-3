extends CanvasLayer

signal action_requested
signal upgrade_requested
signal decor_requested
signal hire_requested(role: String)
signal expansion_requested
signal pause_requested
signal sound_requested

var wallet_label: Label
var till_label: Label
var stage_label: Label
var served_label: Label
var action_button: Button
var sound_button: Button
var staff_panel: PanelContainer
var bottom_bar: PanelContainer
var header_row: HBoxContainer
var root_control: Control
var portrait_layout := false
var tab_buttons: Dictionary = {}
var hire_buttons: Dictionary = {}
var stick: VirtualStick


class VirtualStick extends Control:
	signal direction_changed(value: Vector2)

	var value := Vector2.ZERO
	var active_touch := -1
	var mouse_active := false
	var knob_radius := 31.0

	func _ready() -> void:
		custom_minimum_size = Vector2(158.0, 158.0)
		mouse_filter = Control.MOUSE_FILTER_STOP
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			if event.pressed and active_touch == -1:
				active_touch = event.index
				_update_value(event.position)
			elif not event.pressed and event.index == active_touch:
				active_touch = -1
				_set_value(Vector2.ZERO)
		elif event is InputEventScreenDrag and event.index == active_touch:
			_update_value(event.position)
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			mouse_active = event.pressed
			if mouse_active:
				_update_value(event.position)
			else:
				_set_value(Vector2.ZERO)
		elif event is InputEventMouseMotion and mouse_active:
			_update_value(event.position)

	func _update_value(position: Vector2) -> void:
		var center := size * 0.5
		var offset := position - center
		var radius := minf(size.x, size.y) * 0.35
		_set_value(offset.limit_length(radius) / radius)

	func _set_value(next_value: Vector2) -> void:
		value = next_value
		direction_changed.emit(value)
		queue_redraw()

	func _draw() -> void:
		var center := size * 0.5
		draw_circle(center, minf(size.x, size.y) * 0.47, Color(0.07, 0.12, 0.18, 0.42))
		draw_arc(center, minf(size.x, size.y) * 0.47, 0.0, TAU, 48, Color(1.0, 0.89, 0.66, 0.8), 3.0)
		draw_circle(center + value * (minf(size.x, size.y) * 0.32), knob_radius, Color(1.0, 0.72, 0.34, 0.92))
		draw_arc(center + value * (minf(size.x, size.y) * 0.32), knob_radius, 0.0, TAU, 32, Color(1.0, 0.95, 0.82), 2.0)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 5
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_control = root
	add_child(root)

	var header := PanelContainer.new()
	header.anchor_right = 1.0
	header.offset_left = 12.0
	header.offset_top = 12.0
	header.offset_right = -12.0
	header.offset_bottom = 88.0
	header.add_theme_stylebox_override("panel", _panel_style(Color(0.11, 0.17, 0.21, 0.91)))
	root.add_child(header)
	header_row = HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 20)
	header.add_child(header_row)
	wallet_label = _header_label(header_row, "CASH  $0", Color(1.0, 0.85, 0.39))
	till_label = _header_label(header_row, "TILL  $0", Color(0.63, 0.91, 0.76))
	stage_label = _header_label(header_row, "AREA  1/10", Color(0.76, 0.87, 1.0))
	served_label = _header_label(header_row, "SERVED  0", Color(1.0, 1.0, 1.0))

	staff_panel = PanelContainer.new()
	staff_panel.anchor_left = 1.0
	staff_panel.anchor_right = 1.0
	staff_panel.anchor_top = 1.0
	staff_panel.anchor_bottom = 1.0
	staff_panel.offset_left = -258.0
	staff_panel.offset_right = -12.0
	staff_panel.offset_top = -380.0
	staff_panel.offset_bottom = -112.0
	staff_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.11, 0.17, 0.21, 0.94)))
	staff_panel.visible = false
	root.add_child(staff_panel)
	var staff_actions := VBoxContainer.new()
	staff_actions.add_theme_constant_override("separation", 5)
	staff_panel.add_child(staff_actions)
	for role: String in ["Cashier", "Pizza maker", "Server", "Cleaner"]:
		var button := _make_button("HIRE " + role.to_upper(), staff_actions)
		hire_buttons[role] = button
		button.pressed.connect(_request_hire.bind(role))

	bottom_bar = PanelContainer.new()
	bottom_bar.anchor_left = 0.0
	bottom_bar.anchor_right = 1.0
	bottom_bar.anchor_top = 1.0
	bottom_bar.anchor_bottom = 1.0
	bottom_bar.offset_left = 196.0
	bottom_bar.offset_right = -12.0
	bottom_bar.offset_top = -98.0
	bottom_bar.offset_bottom = -12.0
	bottom_bar.add_theme_stylebox_override("panel", _panel_style(Color(0.11, 0.16, 0.18, 0.96)))
	root.add_child(bottom_bar)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 7)
	bottom_bar.add_child(tabs)
	tab_buttons["menu"] = _make_tab("MENU", tabs)
	tab_buttons["machines"] = _make_tab("MACHINES", tabs)
	tab_buttons["decor"] = _make_tab("DECOR", tabs)
	tab_buttons["employees"] = _make_tab("EMPLOYEES", tabs)
	tab_buttons["management"] = _make_tab("MANAGEMENT", tabs)
	tab_buttons["menu"].pressed.connect(func() -> void: pause_requested.emit())
	tab_buttons["machines"].pressed.connect(func() -> void: upgrade_requested.emit())
	tab_buttons["decor"].pressed.connect(func() -> void: decor_requested.emit())
	tab_buttons["employees"].pressed.connect(_toggle_staff_panel)
	tab_buttons["management"].pressed.connect(func() -> void: expansion_requested.emit())
	sound_button = Button.new()
	sound_button.text = "SND"
	sound_button.custom_minimum_size = Vector2(48.0, 44.0)
	sound_button.add_theme_font_size_override("font_size", 22)
	sound_button.add_theme_stylebox_override("normal", _button_style(Color(0.24, 0.37, 0.36)))
	sound_button.pressed.connect(func() -> void: sound_requested.emit())
	header_row.add_child(sound_button)

	stick = VirtualStick.new()
	stick.anchor_left = 0.0
	stick.anchor_right = 0.0
	stick.anchor_top = 1.0
	stick.anchor_bottom = 1.0
	stick.offset_left = 20.0
	stick.offset_right = 178.0
	stick.offset_top = -180.0
	stick.offset_bottom = -22.0
	root.add_child(stick)
	stick.direction_changed.connect(_send_direction)

	action_button = Button.new()
	action_button.anchor_left = 0.5
	action_button.anchor_right = 0.5
	action_button.anchor_top = 1.0
	action_button.anchor_bottom = 1.0
	action_button.offset_left = -142.0
	action_button.offset_right = 142.0
	action_button.offset_top = -164.0
	action_button.offset_bottom = -104.0
	action_button.add_theme_font_size_override("font_size", 21)
	action_button.add_theme_color_override("font_color", Color(0.16, 0.11, 0.06))
	action_button.add_theme_stylebox_override("normal", _button_style(Color(1.0, 0.75, 0.34)))
	action_button.add_theme_stylebox_override("hover", _button_style(Color(1.0, 0.83, 0.49)))
	action_button.pressed.connect(func() -> void: action_requested.emit())
	root.add_child(action_button)
	set_action("")
	get_viewport().size_changed.connect(_layout_for_viewport)
	_layout_for_viewport()


func refresh(data: Dictionary) -> void:
	wallet_label.text = "CASH  $" + str(int(data.get("wallet", 0)))
	till_label.text = "TILL  $" + str(int(data.get("till", 0)))
	stage_label.text = "AREA  " + str(int(data.get("stage", 1))) + "/10"
	served_label.text = "SERVED  " + str(int(data.get("served", 0)))
	var machines_title := "KITCHEN" if portrait_layout else "MACHINES"
	var team_title := "TEAM" if portrait_layout else "EMPLOYEES"
	var area_title := "AREA" if portrait_layout else "MANAGEMENT"
	tab_buttons["machines"].text = machines_title + "\nLv." + str(int(data.get("upgrade_level", 0))) + "  $" + str(int(data.get("upgrade_cost", 0)))
	tab_buttons["machines"].disabled = not bool(data.get("can_upgrade", false))
	tab_buttons["decor"].text = "DECOR\nLv." + str(int(data.get("decor_level", 0))) + "  $" + str(int(data.get("decor_cost", 0)))
	tab_buttons["decor"].disabled = not bool(data.get("can_decor", false))
	for role: String in hire_buttons:
		var button: Button = hire_buttons[role]
		if bool(data.get("hired_" + role, false)):
			button.text = role.to_upper() + "  HIRED"
			button.disabled = true
		else:
			button.text = "HIRE " + role.to_upper() + "  $" + str(int(data.get("hire_cost_" + role, 0)))
			button.disabled = not bool(data.get("can_hire_" + role, false))
	tab_buttons["employees"].text = team_title + "\n" + str(int(data.get("staff_count", 0))) + "/4"
	tab_buttons["management"].text = area_title + "\n$" + str(int(data.get("expansion_cost", 0))) if int(data.get("stage", 1)) < 10 else area_title + "\nALL OPEN"
	tab_buttons["management"].disabled = not bool(data.get("can_expand", false))
	tab_buttons["menu"].text = "MENU\n" + ("RESUME" if bool(data.get("paused", false)) else "PAUSE")
	sound_button.text = "SND" if bool(data.get("sound_on", true)) else "MUTE"


func set_action(label: String, enabled := true) -> void:
	action_button.visible = not label.is_empty()
	if not label.is_empty():
		action_button.text = label
	action_button.disabled = not enabled


func _header_label(parent: HBoxContainer, text: String, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 23)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _make_button(text: String, parent: VBoxContainer) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 45.0
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 15)
	button.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	button.add_theme_color_override("font_disabled_color", Color(0.68, 0.71, 0.72))
	button.add_theme_stylebox_override("normal", _button_style(Color(0.22, 0.35, 0.39)))
	button.add_theme_stylebox_override("hover", _button_style(Color(0.29, 0.47, 0.49)))
	button.add_theme_stylebox_override("pressed", _button_style(Color(0.16, 0.29, 0.32)))
	button.add_theme_stylebox_override("disabled", _button_style(Color(0.18, 0.23, 0.25)))
	parent.add_child(button)
	return button


func _make_tab(text: String, parent: HBoxContainer) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0.0, 62.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 13)
	button.add_theme_color_override("font_color", Color(1.0, 0.9, 0.69))
	button.add_theme_color_override("font_disabled_color", Color(0.67, 0.67, 0.62))
	button.add_theme_stylebox_override("normal", _button_style(Color(0.21, 0.29, 0.3)))
	button.add_theme_stylebox_override("hover", _button_style(Color(0.3, 0.4, 0.38)))
	button.add_theme_stylebox_override("pressed", _button_style(Color(0.16, 0.23, 0.24)))
	button.add_theme_stylebox_override("disabled", _button_style(Color(0.16, 0.2, 0.2)))
	parent.add_child(button)
	return button


func _button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(10)
	style.content_margin_left = 8.0
	style.content_margin_right = 8.0
	return style


func _panel_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(14)
	style.content_margin_left = 11.0
	style.content_margin_right = 11.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style


func _send_direction(value: Vector2) -> void:
	var player := get_parent().get_node_or_null("Player")
	if player != null:
		player.touch_direction = value


func _request_hire(role: String) -> void:
	hire_requested.emit(role)


func _toggle_staff_panel() -> void:
	staff_panel.visible = not staff_panel.visible


func _layout_for_viewport() -> void:
	if root_control == null or bottom_bar == null:
		return
	var view_size := get_viewport().get_visible_rect().size
	var portrait := view_size.x < view_size.y
	portrait_layout = portrait
	if portrait:
		bottom_bar.offset_left = 10.0
		bottom_bar.offset_right = -10.0
		stick.offset_left = 16.0
		stick.offset_right = 148.0
		stick.offset_top = -266.0
		stick.offset_bottom = -134.0
		action_button.offset_left = -4.0
		action_button.offset_right = 190.0
		action_button.offset_top = -194.0
		action_button.offset_bottom = -136.0
		staff_panel.offset_left = -238.0
		staff_panel.offset_right = -10.0
		header_row.add_theme_constant_override("separation", 5)
		for label: Label in [wallet_label, till_label, stage_label, served_label]:
			label.add_theme_font_size_override("font_size", 15)
		for button: Button in tab_buttons.values():
			button.add_theme_font_size_override("font_size", 10)
	else:
		bottom_bar.offset_left = 196.0
		bottom_bar.offset_right = -12.0
		stick.offset_left = 20.0
		stick.offset_right = 178.0
		stick.offset_top = -180.0
		stick.offset_bottom = -22.0
		action_button.offset_left = -142.0
		action_button.offset_right = 142.0
		action_button.offset_top = -164.0
		action_button.offset_bottom = -104.0
		staff_panel.offset_left = -258.0
		staff_panel.offset_right = -12.0
		header_row.add_theme_constant_override("separation", 20)
		for label: Label in [wallet_label, till_label, stage_label, served_label]:
			label.add_theme_font_size_override("font_size", 23)
		for button: Button in tab_buttons.values():
			button.add_theme_font_size_override("font_size", 13)
