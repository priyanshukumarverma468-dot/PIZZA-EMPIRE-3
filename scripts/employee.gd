extends CharacterBody3D

const ROLE_COLORS := {
	"Cashier": Color(0.27, 0.68, 0.87),
	"Pizza maker": Color(0.94, 0.61, 0.24),
	"Server": Color(0.45, 0.75, 0.42),
	"Cleaner": Color(0.69, 0.47, 0.79),
}

var role := "Server"
var station := Vector3.ZERO
var patrol_points: Array[Vector3] = []
var patrol_index := 0
var stop_timer := 0.0
var body_mesh: MeshInstance3D
var bob_time := 0.0


func configure(employee_role: String, station_position: Vector3) -> void:
	role = employee_role
	station = station_position
	if role == "Cleaner":
		position = station_position + Vector3(0.0, 0.0, 1.4)
		patrol_points = [
			Vector3(-5.4, 0.0, -0.1),
			Vector3(-5.3, 0.0, 3.8),
			Vector3(-8.8, 0.0, 3.8),
			Vector3(-8.8, 0.0, -3.2),
		]
	else:
		position = station_position + Vector3(0.0, 0.0, 1.1)


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	floor_snap_length = 0.2
	_build_person()


func _physics_process(delta: float) -> void:
	if role == "Cleaner" and stop_timer > 0.0:
		stop_timer -= delta
		velocity.x = 0.0
		velocity.z = 0.0
		if not is_on_floor():
			velocity.y -= 9.8 * delta
		else:
			velocity.y = 0.0
		move_and_slide()
		return

	var target := station + Vector3(0.0, 0.0, 0.75)
	if role == "Cleaner" and patrol_points.size() > 0:
		target = patrol_points[patrol_index]
	var offset := target - global_position
	offset.y = 0.0
	if offset.length() > 0.12:
		var direction := offset.normalized()
		velocity.x = direction.x * 2.8
		velocity.z = direction.z * 2.8
		rotation.y = atan2(-direction.x, -direction.z)
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		if role == "Cleaner" and patrol_points.size() > 0:
			patrol_index = (patrol_index + 1) % patrol_points.size()
			stop_timer = 1.4
	if not is_on_floor():
		velocity.y -= 9.8 * delta
	else:
		velocity.y = 0.0
	move_and_slide()
	bob_time += delta
	if body_mesh != null:
		body_mesh.position.y = 0.64 + (sin(bob_time * 3.0) * 0.025 if velocity.length_squared() > 0.1 else 0.0)


func _build_person() -> void:
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 1.28
	var collider := CollisionShape3D.new()
	collider.shape = capsule
	collider.position.y = 0.64
	add_child(collider)

	body_mesh = MeshInstance3D.new()
	var body := CapsuleMesh.new()
	body.radius = 0.29
	body.height = 0.9
	body_mesh.mesh = body
	body_mesh.position.y = 0.64
	body_mesh.material_override = _material(ROLE_COLORS.get(role, Color.WHITE))
	add_child(body_mesh)

	var head := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.2
	sphere.height = 0.4
	head.mesh = sphere
	head.position.y = 1.28
	head.material_override = _material(Color(0.92, 0.69, 0.51))
	add_child(head)

	var hat := MeshInstance3D.new()
	var hat_mesh := CylinderMesh.new()
	hat_mesh.top_radius = 0.14
	hat_mesh.bottom_radius = 0.21
	hat_mesh.height = 0.12
	hat.mesh = hat_mesh
	hat.position.y = 1.53
	hat.material_override = _material(ROLE_COLORS.get(role, Color.WHITE))
	add_child(hat)


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.85
	return material
