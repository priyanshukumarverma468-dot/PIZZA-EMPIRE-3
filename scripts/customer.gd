extends CharacterBody3D

const WALK_SPEED := 1.9

var game: Node
var route: Array[Vector3] = []
var route_index := 0
var state := "entering"
var pizza_step := 0
var body_mesh: MeshInstance3D


func configure(game_node: Node, path: Array[Vector3], outfit: Color) -> void:
	game = game_node
	route = path
	if route.size() > 0:
		position = route[0]
		route_index = 1
	_build_person(outfit)


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.25
	if body_mesh == null:
		_build_person(Color(0.78, 0.34, 0.28))


func _physics_process(_delta: float) -> void:
	if state != "entering" and state != "leaving":
		velocity = Vector3.ZERO
		return
	if route_index >= route.size():
		velocity = Vector3.ZERO
		if state == "entering":
			state = "waiting"
			if is_instance_valid(game):
				game.customer_arrived(self)
		else:
			if is_instance_valid(game):
				game.customer_exited(self)
			queue_free()
		return

	var target := route[route_index]
	var offset := target - global_position
	offset.y = 0.0
	if offset.length() < 0.16:
		global_position.x = target.x
		global_position.z = target.z
		route_index += 1
		return
	var direction := offset.normalized()
	velocity = Vector3(direction.x * WALK_SPEED, 0.0, direction.z * WALK_SPEED)
	if not is_on_floor():
		velocity.y = -9.8 * get_physics_process_delta_time()
	else:
		velocity.y = 0.0
	move_and_slide()
	rotation.y = atan2(-direction.x, -direction.z)


func serve() -> void:
	if state != "waiting":
		return
	state = "leaving"
	route = [Vector3(1.0, 0.0, 6.0), Vector3(0.0, 0.0, 8.5)]
	route_index = 0


func _build_person(outfit: Color) -> void:
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 1.25
	var collider := CollisionShape3D.new()
	collider.shape = capsule
	collider.position.y = 0.63
	add_child(collider)

	body_mesh = MeshInstance3D.new()
	var body := CapsuleMesh.new()
	body.radius = 0.29
	body.height = 0.9
	body_mesh.mesh = body
	body_mesh.position.y = 0.61
	body_mesh.material_override = _material(outfit)
	add_child(body_mesh)

	var head := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.2
	sphere.height = 0.4
	head.mesh = sphere
	head.position.y = 1.24
	head.material_override = _material(Color(0.91, 0.68, 0.5))
	add_child(head)


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	return material
