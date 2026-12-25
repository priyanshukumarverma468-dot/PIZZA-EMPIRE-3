extends Node3D

const CUSTOMER_SCRIPT = preload("res://scripts/customer.gd")
const EMPLOYEE_SCRIPT = preload("res://scripts/employee.gd")
const HUD_SCRIPT = preload("res://scripts/hud.gd")
const SAVE_PATH := "user://pizza_empire_3.cfg"
const STAFF_COSTS := {
	"Cashier": 190,
	"Pizza maker": 240,
	"Server": 210,
	"Cleaner": 145,
}
const STAFF_STATIONS := {
	"Cashier": "register",
	"Pizza maker": "prep",
	"Server": "serve",
	"Cleaner": "rest",
}
const CUSTOMER_OUTFITS := [
	Color(0.82, 0.35, 0.26),
	Color(0.26, 0.49, 0.79),
	Color(0.81, 0.56, 0.2),
	Color(0.43, 0.68, 0.4),
	Color(0.66, 0.43, 0.75),
]
const EXPANSION_SPOTS := [
	Vector3(-4.3, 0.0, -6.3),
	Vector3(-1.3, 0.0, -6.3),
	Vector3(1.7, 0.0, -6.3),
	Vector3(4.7, 0.0, -6.3),
	Vector3(7.5, 0.0, -6.3),
	Vector3(-7.2, 0.0, 5.5),
	Vector3(-3.8, 0.0, 5.5),
	Vector3(8.2, 0.0, 5.5),
	Vector3(8.2, 0.0, 0.0),
]

@onready var player: CharacterBody3D = $Player

var wallet := 300
var till := 0
var unlocked_stage := 1
var upgrade_level := 0
var decor_level := 0
var customers_served := 0
var cleanliness := 100.0
var sound_on := true
var paused := false
var employees: Dictionary = {}
var customers: Array[Node3D] = []
var waiting_customers: Array[Node3D] = []
var station_positions: Dictionary = {
	"order": Vector3(4.4, 0.0, 2.7),
	"prep": Vector3(-5.0, 0.0, -0.5),
	"oven": Vector3(-1.7, 0.0, -0.5),
	"serve": Vector3(2.1, 0.0, -0.5),
	"register": Vector3(5.1, 0.0, 1.4),
	"rest": Vector3(-7.4, 0.0, -7.1),
}

var hud: CanvasLayer
var current_station := ""
var spawn_clock := 3.0
var employee_clock := 0.0
var hud_clock := 0.0
var sound_player: AudioStreamPlayer


func _ready() -> void:
	_setup_lighting()
	_build_restaurant()
	_load_progress()
	_build_unlocked_areas()
	_restore_employees()
	_setup_sound()
	hud = HUD_SCRIPT.new()
	add_child(hud)
	hud.action_requested.connect(_on_action)
	hud.upgrade_requested.connect(_buy_upgrade)
	hud.decor_requested.connect(_buy_decor)
	hud.hire_requested.connect(_hire_employee)
	hud.expansion_requested.connect(_expand_restaurant)
	hud.pause_requested.connect(_toggle_pause)
	hud.sound_requested.connect(_toggle_sound)
	_refresh_hud()


func _exit_tree() -> void:
	if sound_player != null:
		sound_player.stop()


func _process(delta: float) -> void:
	if paused:
		return
	spawn_clock -= delta
	if spawn_clock <= 0.0:
		_try_spawn_customer()
		spawn_clock = maxf(3.5, 8.5 - unlocked_stage * 0.45)

	employee_clock += delta
	if employee_clock >= 1.1:
		employee_clock = 0.0
		_run_employee_tasks()

	hud_clock += delta
	if hud_clock >= 0.2:
		hud_clock = 0.0
		_update_station_prompt()
		_refresh_hud()
		_follow_player_with_camera()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and not paused:
		_on_action()


func customer_arrived(customer: Node3D) -> void:
	if not is_instance_valid(customer) or waiting_customers.has(customer):
		return
	waiting_customers.append(customer)
	_play_click()
	_refresh_hud()


func customer_exited(customer: Node3D) -> void:
	customers.erase(customer)


func _setup_lighting() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.26, 0.47, 0.63)
	sky_material.sky_horizon_color = Color(0.74, 0.81, 0.78)
	sky_material.ground_bottom_color = Color(0.24, 0.27, 0.28)
	sky_material.ground_horizon_color = Color(0.63, 0.68, 0.63)
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.72, 0.68, 0.58)
	environment.ambient_light_energy = 0.72
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 1.1
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-48.0, -28.0, 0.0)
	light.light_color = Color(1.0, 0.83, 0.66)
	light.light_energy = 1.35
	light.shadow_enabled = true
	light.directional_shadow_max_distance = 32.0
	add_child(light)

	var camera := Camera3D.new()
	camera.name = "RestaurantCamera"
	camera.current = true
	camera.position = Vector3(0.0, 15.0, 17.0)
	camera.rotation_degrees = Vector3(-39.0, 0.0, 0.0)
	camera.fov = 52.0
	add_child(camera)


func _follow_player_with_camera() -> void:
	var camera := get_node_or_null("RestaurantCamera") as Camera3D
	if camera == null or player == null:
		return
	var target := player.global_position + Vector3(0.0, 0.0, -1.7)
	var portrait := get_viewport().get_visible_rect().size.x < get_viewport().get_visible_rect().size.y
	var camera_offset := Vector3(0.0, 23.0, 24.0) if portrait else Vector3(0.0, 15.0, 17.0)
	camera.fov = 62.0 if portrait else 52.0
	var desired := target + camera_offset
	camera.global_position = camera.global_position.lerp(desired, 0.12)
	camera.look_at(target, Vector3.UP)


func _build_restaurant() -> void:
	var world_root := Node3D.new()
	world_root.name = "Restaurant"
	add_child(world_root)
	_make_box(world_root, Vector3(0.0, -0.25, 0.0), Vector3(20.0, 0.5, 18.0), Color(0.63, 0.41, 0.26), true)
	_build_floor_tiles(world_root)
	_build_walls(world_root)
	_build_windows(world_root)
	_build_sign(world_root, "EMBER & CRUST", Vector3(-5.1, 3.15, -8.65), Color(1.0, 0.75, 0.34), 0.008)
	_build_sign(world_root, "ORDER HERE", Vector3(4.0, 3.2, -8.62), Color(1.0, 0.4, 0.24), 0.009)
	_build_sign(world_root, "HOT  •  FRESH  •  HANDMADE", Vector3(0.2, 2.8, -8.62), Color(0.99, 0.87, 0.58), 0.0055)
	_build_pendant_lights(world_root)
	_build_kitchen(world_root)
	_build_cash_register(world_root)
	_build_initial_dining(world_root)
	_build_rest_area(world_root)
	_build_entry_mat(world_root)


func _build_floor_tiles(parent: Node3D) -> void:
	var tile_colors := [
		Color(0.82, 0.66, 0.46),
		Color(0.77, 0.6, 0.41),
		Color(0.85, 0.7, 0.51),
	]
	for row in range(4):
		for column in range(4):
			var color: Color = tile_colors[(row + column) % tile_colors.size()]
			_make_box(
				parent,
				Vector3(-7.5 + column * 5.0, 0.012, -6.0 + row * 4.0),
				Vector3(4.96, 0.025, 3.96),
				color
			)


func _build_walls(parent: Node3D) -> void:
	var brick := Color(0.48, 0.19, 0.11)
	var brick_light := Color(0.63, 0.27, 0.15)
	_make_box(parent, Vector3(0.0, 1.65, -9.0), Vector3(20.0, 3.3, 0.35), brick, true)
	_make_box(parent, Vector3(-10.0, 1.65, 0.0), Vector3(0.35, 3.3, 18.0), brick, true)
	_make_box(parent, Vector3(10.0, 1.65, 0.0), Vector3(0.35, 3.3, 18.0), brick, true)
	_make_box(parent, Vector3(-5.7, 1.55, 9.0), Vector3(8.6, 3.1, 0.35), brick, true)
	_make_box(parent, Vector3(5.7, 1.55, 9.0), Vector3(8.6, 3.1, 0.35), brick, true)
	_make_box(parent, Vector3(0.0, 3.23, -8.72), Vector3(19.4, 0.18, 0.16), Color(0.25, 0.13, 0.08))
	_make_box(parent, Vector3(0.0, 0.15, -8.72), Vector3(19.4, 0.22, 0.16), Color(0.29, 0.15, 0.08))
	_make_box(parent, Vector3(0.0, 3.5, 0.0), Vector3(20.0, 0.22, 18.0), Color(0.34, 0.25, 0.18))
	for row in range(2):
		for column in range(7):
			var x := -8.2 + column * 2.7 + (1.3 if row % 2 == 1 else 0.0)
			if x < 9.0:
				_make_box(parent, Vector3(x, 1.1 + row * 1.0, -8.78), Vector3(2.5, 0.035, 0.03), brick_light)


func _build_windows(parent: Node3D) -> void:
	for index in range(3):
		var z := -5.7 + index * 3.2
		_make_box(parent, Vector3(-9.77, 2.0, z), Vector3(0.045, 1.7, 2.35), Color(0.26, 0.57, 0.66))
		_make_box(parent, Vector3(-9.72, 2.0, z), Vector3(0.08, 0.1, 2.5), Color(0.24, 0.13, 0.08))
		_make_box(parent, Vector3(-9.72, 2.0, z), Vector3(0.08, 1.85, 0.1), Color(0.24, 0.13, 0.08))
		_make_box(parent, Vector3(-9.68, 2.0, z), Vector3(0.14, 0.05, 2.55), Color(0.24, 0.13, 0.08))


func _build_pendant_lights(parent: Node3D) -> void:
	for x in [-6.0, -1.0, 4.5]:
		_make_box(parent, Vector3(x, 3.15, -3.2), Vector3(0.035, 0.7, 0.035), Color(0.17, 0.13, 0.1))
		_make_box(parent, Vector3(x, 2.78, -3.2), Vector3(0.5, 0.12, 0.5), Color(0.22, 0.14, 0.08))
		var bulb := _make_sphere(parent, Vector3(x, 2.66, -3.2), 0.14, Color(1.0, 0.78, 0.43))
		var bulb_material := bulb.material_override as StandardMaterial3D
		bulb_material.emission_enabled = true
		bulb_material.emission = Color(1.0, 0.55, 0.2)
		bulb_material.emission_energy_multiplier = 1.2


func _build_kitchen(parent: Node3D) -> void:
	var prep := Vector3(-5.0, 0.0, -0.5)
	var oven := Vector3(-1.7, 0.0, -0.5)
	var serve := Vector3(2.1, 0.0, -0.5)
	_build_counter(parent, Vector3(prep.x, 0.0, prep.z - 0.9), Vector3(3.0, 1.0, 1.05), Color(0.44, 0.25, 0.13))
	_build_station_label(parent, "PIZZA PREP", Vector3(prep.x, 2.1, prep.z - 0.7), Color(1.0, 0.83, 0.48))
	_build_box(parent, Vector3(prep.x - 0.55, 1.18, prep.z - 0.82), Vector3(0.46, 0.14, 0.46), Color(0.93, 0.7, 0.35))
	_build_box(parent, Vector3(prep.x, 1.19, prep.z - 0.82), Vector3(0.4, 0.14, 0.4), Color(0.77, 0.26, 0.13))
	_build_box(parent, Vector3(prep.x + 0.52, 1.18, prep.z - 0.82), Vector3(0.42, 0.14, 0.42), Color(0.46, 0.62, 0.31))
	_create_pizza(parent, Vector3(prep.x, 1.35, prep.z - 0.8), 0.64)

	_build_counter(parent, Vector3(oven.x, 0.0, oven.z - 0.9), Vector3(2.7, 1.0, 1.05), Color(0.4, 0.24, 0.14))
	_build_station_label(parent, "STONE OVEN", Vector3(oven.x, 2.1, oven.z - 0.65), Color(1.0, 0.69, 0.38))
	_build_box(parent, Vector3(oven.x, 1.56, oven.z - 0.7), Vector3(1.45, 1.05, 0.72), Color(0.32, 0.34, 0.34))
	_build_box(parent, Vector3(oven.x, 1.37, oven.z - 0.3), Vector3(0.86, 0.38, 0.08), Color(0.11, 0.12, 0.12))
	_build_box(parent, Vector3(oven.x, 1.35, oven.z - 0.245), Vector3(0.44, 0.035, 0.025), Color(0.98, 0.39, 0.12))
	_create_pizza(parent, Vector3(oven.x, 1.35, oven.z - 0.24), 0.46)

	_build_counter(parent, Vector3(serve.x, 0.0, serve.z - 0.9), Vector3(2.8, 1.0, 1.05), Color(0.49, 0.27, 0.13))
	_build_station_label(parent, "PICKUP", Vector3(serve.x, 2.1, serve.z - 0.65), Color(1.0, 0.83, 0.48))
	_create_pizza(parent, Vector3(serve.x, 1.18, serve.z - 0.72), 0.72)

	_build_counter(parent, Vector3(4.3, 0.0, 3.3), Vector3(5.3, 1.08, 0.9), Color(0.42, 0.24, 0.12))
	_build_box(parent, Vector3(4.3, 1.12, 3.3), Vector3(5.5, 0.16, 1.05), Color(0.67, 0.42, 0.22))
	_build_box(parent, Vector3(4.8, 1.55, 3.08), Vector3(0.72, 0.42, 0.08), Color(0.14, 0.19, 0.18))
	_build_station_label(parent, "CUSTOMER COUNTER", Vector3(4.4, 2.15, 3.1), Color(1.0, 0.75, 0.39))

	for x in [-7.3, -4.3, -1.3, 1.7, 4.7, 7.5]:
		_build_wall_shelf(parent, Vector3(x, 2.55, -8.45))
	_create_pizza(parent, Vector3(-5.8, 2.05, -8.34), 0.45)
	_create_pizza(parent, Vector3(-1.0, 2.05, -8.34), 0.45)
	_create_pizza(parent, Vector3(3.8, 2.05, -8.34), 0.45)


func _build_cash_register(parent: Node3D) -> void:
	var pos := Vector3(5.1, 1.68, 2.85)
	_build_box(parent, pos, Vector3(0.58, 0.5, 0.3), Color(0.2, 0.26, 0.26))
	_build_box(parent, pos + Vector3(0.0, 0.34, -0.06), Vector3(0.62, 0.4, 0.08), Color(0.08, 0.13, 0.13))
	_build_box(parent, pos + Vector3(0.0, 0.36, -0.01), Vector3(0.5, 0.27, 0.025), Color(0.35, 0.75, 0.54))
	_build_station_label(parent, "CASHIER", Vector3(5.0, 2.35, 2.75), Color(0.93, 0.98, 0.77))


func _build_initial_dining(parent: Node3D) -> void:
	for index in range(4):
		var x := -7.2 + (index % 2) * 3.4
		var z := -1.0 + floori(float(index) / 2.0) * 4.0
		_build_dining_table(parent, Vector3(x, 0.0, z), 0)
	_build_planter(parent, Vector3(-8.8, 0.0, 4.6))
	_build_planter(parent, Vector3(-8.8, 0.0, -3.7))


func _build_dining_table(parent: Node3D, position: Vector3, variation: int) -> void:
	var wood := Color(0.38, 0.2, 0.1) if variation % 2 == 0 else Color(0.45, 0.25, 0.12)
	_build_box(parent, position + Vector3(0.0, 0.78, 0.0), Vector3(1.65, 0.16, 1.1), wood, true)
	_build_box(parent, position + Vector3(0.0, 0.69, 0.0), Vector3(1.72, 0.05, 1.16), Color(0.7, 0.43, 0.23))
	_build_box(parent, position + Vector3(0.0, 0.35, 0.0), Vector3(0.14, 0.7, 0.14), wood)
	for x_offset in [-0.92, 0.92]:
		_build_box(parent, position + Vector3(x_offset, 0.45, 0.0), Vector3(0.48, 0.14, 0.48), Color(0.61, 0.21, 0.15))
		_build_box(parent, position + Vector3(x_offset, 0.76, 0.18), Vector3(0.45, 0.62, 0.13), Color(0.51, 0.16, 0.12))
	_create_pizza(parent, position + Vector3(0.0, 0.84, 0.0), 0.36)


func _build_planter(parent: Node3D, position: Vector3) -> void:
	_build_box(parent, position + Vector3(0.0, 0.35, 0.0), Vector3(0.85, 0.65, 0.8), Color(0.36, 0.2, 0.11))
	for offset in [Vector3(-0.2, 0.9, 0.0), Vector3(0.2, 1.05, 0.1), Vector3(0.0, 1.15, -0.16)]:
		_make_sphere(parent, position + offset, 0.34, Color(0.25, 0.47, 0.23))


func _build_rest_area(parent: Node3D) -> void:
	_build_box(parent, Vector3(-7.4, 0.52, -7.1), Vector3(1.7, 1.0, 0.8), Color(0.3, 0.35, 0.34))
	_build_box(parent, Vector3(-7.4, 1.08, -7.08), Vector3(1.85, 0.12, 0.92), Color(0.77, 0.59, 0.36))
	_build_station_label(parent, "STAFF BREAK", Vector3(-7.4, 2.1, -7.1), Color(0.76, 0.91, 0.76))


func _build_entry_mat(parent: Node3D) -> void:
	_build_box(parent, Vector3(0.0, 0.035, 7.15), Vector3(3.1, 0.07, 1.1), Color(0.42, 0.17, 0.12))
	_build_sign(parent, "WELCOME  •  FRESH FROM OUR OVEN", Vector3(0.0, 2.55, 8.72), Color(1.0, 0.79, 0.45), 0.005)


func _build_expansion_area(parent: Node3D, stage: int) -> void:
	if stage < 1 or stage > EXPANSION_SPOTS.size():
		return
	var spot: Vector3 = EXPANSION_SPOTS[stage - 1]
	_build_dining_table(parent, spot, stage)
	if stage % 2 == 0:
		_build_planter(parent, spot + Vector3(0.0, 0.0, 1.3))
	else:
		_build_box(parent, spot + Vector3(0.0, 0.6, -1.1), Vector3(0.9, 1.2, 0.35), Color(0.38, 0.23, 0.15))
		_build_sign(parent, "OPEN", spot + Vector3(0.0, 1.45, -1.3), Color(0.62, 0.92, 0.58), 0.004)


func _build_unlocked_areas() -> void:
	for stage in range(1, unlocked_stage):
		_build_expansion_area($Restaurant, stage)


func _build_counter(parent: Node3D, position: Vector3, size: Vector3, color: Color) -> void:
	_make_box(parent, position + Vector3(0.0, size.y * 0.45, 0.0), Vector3(size.x, size.y * 0.88, size.z * 0.68), color, true)
	_make_box(parent, position + Vector3(0.0, size.y * 0.96, 0.0), Vector3(size.x + 0.12, 0.13, size.z), Color(0.68, 0.43, 0.23), true)
	for x_offset in [-size.x * 0.4, size.x * 0.4]:
		_make_box(parent, position + Vector3(x_offset, size.y * 0.45, size.z * 0.36), Vector3(0.08, size.y * 0.62, 0.035), Color(0.79, 0.53, 0.27))


func _build_wall_shelf(parent: Node3D, position: Vector3) -> void:
	_make_box(parent, position, Vector3(1.1, 0.12, 0.48), Color(0.31, 0.17, 0.09))
	_make_box(parent, position + Vector3(0.0, 0.08, 0.2), Vector3(1.0, 0.07, 0.05), Color(0.75, 0.48, 0.24))


func _build_station_label(parent: Node3D, text: String, position: Vector3, color: Color) -> void:
	_build_sign(parent, text, position, color, 0.0048)


func _build_sign(parent: Node3D, text: String, position: Vector3, color: Color, pixel_size: float) -> void:
	var label := Label3D.new()
	label.text = text
	label.position = position
	label.pixel_size = pixel_size
	label.font_size = 56
	label.outline_size = 8
	label.modulate = color
	label.outline_modulate = Color(0.12, 0.08, 0.05)
	label.shaded = false
	parent.add_child(label)


func _create_pizza(parent: Node3D, position: Vector3, radius: float) -> void:
	_make_cylinder(parent, position, radius, 0.12, Color(0.75, 0.4, 0.16))
	var cheese := _make_cylinder(parent, position + Vector3(0.0, 0.065, 0.0), radius * 0.82, 0.035, Color(0.97, 0.75, 0.32))
	for index in range(4):
		var angle := TAU * float(index) / 5.0
		var pepperoni_pos := position + Vector3(cos(angle) * radius * 0.44, 0.1, sin(angle) * radius * 0.44)
		_make_sphere(parent, pepperoni_pos, radius * 0.18, Color(0.7, 0.17, 0.1))


func _make_sphere(parent: Node3D, position: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	mesh_instance.mesh = sphere
	mesh_instance.position = position
	mesh_instance.material_override = _material(color)
	parent.add_child(mesh_instance)
	return mesh_instance


func _make_cylinder(parent: Node3D, position: Vector3, radius: float, height: float, color: Color) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = height
	mesh_instance.mesh = cylinder
	mesh_instance.position = position
	mesh_instance.material_override = _material(color)
	parent.add_child(mesh_instance)
	return mesh_instance


func _make_box(parent: Node3D, position: Vector3, size: Vector3, color: Color, collision := false) -> Node3D:
	var root: Node3D
	if collision:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = size
		shape.shape = box_shape
		body.add_child(shape)
		root = body
	else:
		root = Node3D.new()
	var mesh_instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh_instance.mesh = box
	mesh_instance.material_override = _material(color)
	root.add_child(mesh_instance)
	root.position = position
	parent.add_child(root)
	return root


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.88
	return material


func _build_box(parent: Node3D, position: Vector3, size: Vector3, color: Color, collision := false) -> Node3D:
	return _make_box(parent, position, size, color, collision)


func _try_spawn_customer() -> void:
	var max_customers := mini(5, 2 + unlocked_stage)
	if customers.size() >= max_customers:
		return
	var queue_index := customers.size()
	var queue_position := Vector3(4.35 + (queue_index % 2) * 0.62, 0.0, 4.15 + floori(float(queue_index) / 2.0) * 0.55)
	var customer := CUSTOMER_SCRIPT.new() as CharacterBody3D
	customer.name = "Customer_%d" % (customers_served + customers.size() + 1)
	var path: Array[Vector3] = [
		Vector3(0.0, 0.0, 8.45),
		Vector3(0.0, 0.0, 5.2),
		Vector3(2.7, 0.0, 4.0),
		queue_position,
	]
	customer.configure(self, path, CUSTOMER_OUTFITS[randi_range(0, CUSTOMER_OUTFITS.size() - 1)])
	add_child(customer)
	customers.append(customer)


func _update_station_prompt() -> void:
	var closest := ""
	var closest_distance := 100000.0
	for station_name: String in station_positions:
		if station_name == "rest" or station_name == "order":
			continue
		var station: Vector3 = station_positions[station_name]
		var distance := Vector2(player.global_position.x - station.x, player.global_position.z - station.z).length()
		if distance < 2.0 and distance < closest_distance:
			closest = station_name
			closest_distance = distance
	current_station = closest
	var prompt := ""
	var can_act := false
	match current_station:
		"prep":
			var prep_count := _count_orders_at_step(0)
			prompt = "PREP PIZZA  •  " + str(prep_count) + " ORDERS" if prep_count > 0 else "WAITING FOR ORDERS"
			can_act = prep_count > 0
		"oven":
			var bake_count := _count_orders_at_step(1)
			prompt = "BAKE PIZZA  •  " + str(bake_count) + " READY" if bake_count > 0 else "OVEN READY"
			can_act = bake_count > 0
		"serve":
			var serve_count := _count_orders_at_step(2)
			prompt = "SERVE ORDER  •  " + str(serve_count) + " READY" if serve_count > 0 else "NO PIZZAS TO SERVE"
			can_act = serve_count > 0
		"register":
			if till > 0:
				prompt = "COLLECT CASH  •  $" + str(till)
				can_act = true
	if hud != null:
		hud.set_action(prompt, can_act)


func _on_action() -> void:
	match current_station:
		"prep":
			advance_order(0)
		"oven":
			advance_order(1)
		"serve":
			serve_order()
		"register":
			_collect_till()
		"rest":
			pass
	if not current_station.is_empty():
		_play_click()


func advance_order(required_step: int) -> bool:
	for customer in waiting_customers:
		if is_instance_valid(customer) and customer.pizza_step == required_step:
			customer.pizza_step += 1
			_refresh_hud()
			return true
	return false


func serve_order() -> bool:
	for customer in waiting_customers:
		if is_instance_valid(customer) and customer.pizza_step >= 2:
			waiting_customers.erase(customer)
			var reward := 18 + unlocked_stage * 4 + upgrade_level * 3
			var cleanliness_bonus := 0.75 + cleanliness * 0.0025
			till += roundi(reward * cleanliness_bonus)
			customers_served += 1
			cleanliness = maxf(0.0, cleanliness - 4.0)
			customer.serve()
			_save_progress()
			_refresh_hud()
			return true
	return false


func _collect_till() -> void:
	if till <= 0:
		return
	wallet += till
	till = 0
	_save_progress()
	_refresh_hud()


func _run_employee_tasks() -> void:
	for role: String in employees:
		match role:
			"Cashier":
				_collect_till()
			"Pizza maker":
				if not advance_order(1):
					advance_order(0)
			"Server":
				serve_order()
			"Cleaner":
				cleanliness = minf(100.0, cleanliness + 2.5)


func _hire_employee(role: String) -> void:
	if not STAFF_COSTS.has(role) or employees.has(role):
		return
	var cost: int = STAFF_COSTS[role]
	if wallet < cost:
		return
	wallet -= cost
	var employee := EMPLOYEE_SCRIPT.new() as CharacterBody3D
	employee.name = role.replace(" ", "") + "Employee"
	var station_name: String = STAFF_STATIONS[role]
	employee.configure(role, station_positions[station_name])
	add_child(employee)
	employees[role] = employee
	_play_click()
	_save_progress()
	_refresh_hud()


func _buy_upgrade() -> void:
	var cost := _upgrade_cost()
	if wallet < cost:
		return
	wallet -= cost
	upgrade_level += 1
	_play_click()
	_save_progress()
	_refresh_hud()


func _buy_decor() -> void:
	var cost := _decor_cost()
	if wallet < cost:
		return
	wallet -= cost
	decor_level += 1
	var decoration_position := Vector3(-8.4, 0.0, 6.0 - float((decor_level - 1) % 4) * 1.2)
	_build_planter($Restaurant, decoration_position)
	_play_click()
	_save_progress()
	_refresh_hud()


func _expand_restaurant() -> void:
	if unlocked_stage >= 10:
		return
	var cost := _expansion_cost()
	if wallet < cost:
		return
	wallet -= cost
	unlocked_stage += 1
	_build_expansion_area($Restaurant, unlocked_stage - 1)
	_play_click()
	_save_progress()
	_refresh_hud()


func _upgrade_cost() -> int:
	return 120 + upgrade_level * 105


func _expansion_cost() -> int:
	return 180 + unlocked_stage * 150


func _decor_cost() -> int:
	return 130 + decor_level * 125


func _refresh_hud() -> void:
	if hud == null:
		return
	var data := {
		"wallet": wallet,
		"till": till,
		"stage": unlocked_stage,
		"served": customers_served,
		"upgrade_level": upgrade_level,
		"upgrade_cost": _upgrade_cost(),
		"decor_level": decor_level,
		"decor_cost": _decor_cost(),
		"expansion_cost": _expansion_cost(),
		"can_upgrade": wallet >= _upgrade_cost(),
		"can_decor": wallet >= _decor_cost(),
		"can_expand": unlocked_stage < 10 and wallet >= _expansion_cost(),
		"sound_on": sound_on,
		"paused": paused,
		"staff_count": employees.size(),
	}
	for role: String in STAFF_COSTS:
		data["hired_" + role] = employees.has(role)
		data["hire_cost_" + role] = STAFF_COSTS[role]
		data["can_hire_" + role] = not employees.has(role) and wallet >= STAFF_COSTS[role]
	hud.refresh(data)


func _toggle_pause() -> void:
	paused = not paused
	get_tree().paused = paused
	_save_progress()
	_refresh_hud()


func _toggle_sound() -> void:
	sound_on = not sound_on
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), not sound_on)
	_save_progress()
	_refresh_hud()


func _setup_sound() -> void:
	sound_player = AudioStreamPlayer.new()
	var wav := AudioStreamWAV.new()
	var sample_count := 2205
	wav.mix_rate = 22050
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.stereo = false
	var audio_data := PackedByteArray()
	audio_data.resize(sample_count * 2)
	for index in range(sample_count):
		var envelope := 1.0 - float(index) / sample_count
		var sample := sin(TAU * 620.0 * float(index) / wav.mix_rate) * envelope * 0.14
		audio_data.encode_s16(index * 2, int(sample * 32767.0))
	wav.data = audio_data
	sound_player.stream = wav
	add_child(sound_player)
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), not sound_on)


func _play_click() -> void:
	if sound_on and sound_player != null and not sound_player.playing:
		sound_player.play()


func _restore_employees() -> void:
	var saved_roles: Variant = _read_saved_value("staff", [])
	if not saved_roles is Array:
		return
	for role: Variant in saved_roles:
		if role is String and STAFF_COSTS.has(role):
			var employee := EMPLOYEE_SCRIPT.new() as CharacterBody3D
			employee.name = role.replace(" ", "") + "Employee"
			employee.configure(role, station_positions[STAFF_STATIONS[role]])
			add_child(employee)
			employees[role] = employee


func _load_progress() -> void:
	var config := ConfigFile.new()
	var error := config.load(SAVE_PATH)
	if error != OK:
		if error != ERR_FILE_NOT_FOUND:
			push_warning("Could not read saved restaurant progress: %s" % error_string(error))
		return
	wallet = maxi(0, int(config.get_value("game", "wallet", wallet)))
	till = maxi(0, int(config.get_value("game", "till", till)))
	unlocked_stage = clampi(int(config.get_value("game", "stage", unlocked_stage)), 1, 10)
	upgrade_level = clampi(int(config.get_value("game", "upgrade_level", upgrade_level)), 0, 100)
	decor_level = clampi(int(config.get_value("game", "decor_level", decor_level)), 0, 100)
	customers_served = maxi(0, int(config.get_value("game", "customers_served", customers_served)))
	cleanliness = clampf(float(config.get_value("game", "cleanliness", cleanliness)), 0.0, 100.0)
	sound_on = bool(config.get_value("game", "sound_on", sound_on))


func _save_progress() -> void:
	var config := ConfigFile.new()
	config.set_value("game", "wallet", wallet)
	config.set_value("game", "till", till)
	config.set_value("game", "stage", unlocked_stage)
	config.set_value("game", "upgrade_level", upgrade_level)
	config.set_value("game", "decor_level", decor_level)
	config.set_value("game", "customers_served", customers_served)
	config.set_value("game", "cleanliness", cleanliness)
	config.set_value("game", "sound_on", sound_on)
	config.set_value("game", "staff", employees.keys())
	var error := config.save(SAVE_PATH)
	if error != OK:
		push_error("Could not save restaurant progress: %s" % error_string(error))


func _read_saved_value(key: String, default_value: Variant) -> Variant:
	var config := ConfigFile.new()
	var error := config.load(SAVE_PATH)
	if error != OK:
		return default_value
	return config.get_value("game", key, default_value)


func _count_orders_at_step(step: int) -> int:
	var count := 0
	for customer in waiting_customers:
		if is_instance_valid(customer) and customer.pizza_step == step:
			count += 1
	return count
