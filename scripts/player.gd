extends CharacterBody3D

var touch_direction := Vector2.ZERO
var walk_speed := 5.2
var body_mesh: MeshInstance3D


func _ready() -> void:
	collision_layer = 1
	collision_mask = 1
	floor_snap_length = 0.3

	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.55
	var collider := CollisionShape3D.new()
	collider.shape = capsule
	collider.position.y = 0.77
	add_child(collider)

	body_mesh = MeshInstance3D.new()
	var body := CapsuleMesh.new()
	body.radius = 0.34
	body.height = 1.15
	body_mesh.mesh = body
	body_mesh.position.y = 0.73
	body_mesh.material_override = _material(Color(0.16, 0.38, 0.83))
	add_child(body_mesh)

	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.22
	head_mesh.height = 0.44
	head.mesh = head_mesh
	head.position.y = 1.48
	head.material_override = _material(Color(0.94, 0.68, 0.48))
	add_child(head)

	var hat := MeshInstance3D.new()
	var hat_mesh := CylinderMesh.new()
	hat_mesh.top_radius = 0.2
	hat_mesh.bottom_radius = 0.24
	hat_mesh.height = 0.12
	hat.mesh = hat_mesh
	hat.position.y = 1.72
	hat.material_override = _material(Color(0.96, 0.88, 0.72))
	add_child(hat)


func _physics_process(_delta: float) -> void:
	var keyboard := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var direction_input := touch_direction if touch_direction.length_squared() > keyboard.length_squared() else keyboard
	var direction := Vector3(direction_input.x, 0.0, direction_input.y)
	if direction.length_squared() > 1.0:
		direction = direction.normalized()

	velocity.x = direction.x * walk_speed
	velocity.z = direction.z * walk_speed
	if not is_on_floor():
		velocity.y -= 9.8 * get_physics_process_delta_time()
	else:
		velocity.y = 0.0
	move_and_slide()

	if direction.length_squared() > 0.01:
		rotation.y = atan2(-direction.x, -direction.z)


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.84
	return material
