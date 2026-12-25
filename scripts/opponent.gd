extends CharacterBody3D

const MOVE_SPEED := 1.8
const GRAVITY := 18.0

var health := 3
var is_disabled := false
var attack_cooldown := 0.0
var sight_cooldown := 0.0
var player: CharacterBody3D
var body_material: StandardMaterial3D


func _ready() -> void:
	add_to_group("opponents")
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.8
	var collision := CollisionShape3D.new()
	collision.shape = capsule
	add_child(collision)

	body_material = StandardMaterial3D.new()
	body_material.albedo_color = Color(0.63, 0.37, 0.22)
	var body_mesh := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.38
	mesh.height = 1.8
	body_mesh.mesh = mesh
	body_mesh.material_override = body_material
	add_child(body_mesh)

	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.24
	head_mesh.height = 0.48
	head.mesh = head_mesh
	head.position.y = 0.96
	head.material_override = body_material
	add_child(head)

	player = get_tree().get_first_node_in_group("player") as CharacterBody3D


func _physics_process(delta: float) -> void:
	if is_disabled or not is_instance_valid(player) or player.health <= 0:
		velocity = Vector3.ZERO
		return

	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	sight_cooldown = maxf(0.0, sight_cooldown - delta)
	var offset := player.global_position - global_position
	var distance := offset.length()
	var can_see_player := false
	if sight_cooldown <= 0:
		sight_cooldown = 0.3
		var from := global_position + Vector3.UP * 0.7
		var to := player.global_position + Vector3.UP * 0.4
		var query := PhysicsRayQueryParameters3D.create(from, to)
		query.exclude = [get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		can_see_player = not hit.is_empty() and hit.collider == player

	if distance > 5.0 or not can_see_player:
		var direction := offset
		direction.y = 0
		direction = direction.normalized()
		velocity.x = direction.x * MOVE_SPEED
		velocity.z = direction.z * MOVE_SPEED
		if direction.length_squared() > 0.01:
			look_at(global_position + direction, Vector3.UP)
	else:
		velocity.x = 0
		velocity.z = 0
		if attack_cooldown <= 0:
			attack_cooldown = 1.5
			player.take_damage(8)

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0
	move_and_slide()


func take_hit() -> void:
	if is_disabled:
		return
	health -= 1
	if health <= 0:
		is_disabled = true
		remove_from_group("opponents")
		body_material.albedo_color = Color(0.2, 0.55, 0.48)
		velocity = Vector3.ZERO
