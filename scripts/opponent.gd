extends CharacterBody3D

const MOVE_SPEED := 1.7
const ALERT_SPEED := 3.2
const GRAVITY := 18.0

enum State { PATROL, INVESTIGATE, COMBAT, SURRENDERED }

var health := 4
var is_disabled := false
var attack_cooldown := 0.0
var sight_cooldown := 0.0
var surrender_cooldown := 0.0
var state := State.PATROL
var patrol_points: Array[Vector3] = []
var patrol_index := 0
var last_seen_position := Vector3.ZERO
var name_label: Label3D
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

	name_label = Label3D.new()
	name_label.text = "AMEAÇA"
	name_label.position = Vector3(0, 1.48, 0)
	name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_label.modulate = Color(0.95, 0.44, 0.36)
	name_label.font_size = 24
	add_child(name_label)

	player = get_tree().get_first_node_in_group("player") as CharacterBody3D
	patrol_points = [
		global_position,
		Vector3(global_position.x + 5.0, global_position.y, global_position.z),
		Vector3(global_position.x + 5.0, global_position.y, global_position.z - 5.0),
		Vector3(global_position.x - 4.0, global_position.y, global_position.z - 5.0),
	]


func _physics_process(delta: float) -> void:
	if is_disabled or not is_instance_valid(player) or player.health <= 0:
		velocity = Vector3.ZERO
		return

	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	sight_cooldown = maxf(0.0, sight_cooldown - delta)
	surrender_cooldown = maxf(0.0, surrender_cooldown - delta)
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
		if can_see_player:
			last_seen_position = player.global_position
			state = State.COMBAT

	match state:
		State.PATROL:
			_patrol(delta)
			velocity.y = velocity.y
		State.INVESTIGATE:
			_move_towards(last_seen_position, ALERT_SPEED)
			if global_position.distance_to(last_seen_position) < 2.0:
				state = State.PATROL
		State.COMBAT:
			_combat(delta, distance, can_see_player)
		State.SURRENDERED:
			velocity.x = 0
			velocity.z = 0

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0
	move_and_slide()


func _patrol(_delta: float) -> void:
	if patrol_points.is_empty():
		velocity.x = 0
		velocity.z = 0
		return
	var target: Vector3 = patrol_points[patrol_index]
	if global_position.distance_to(target) < 1.2:
		patrol_index = (patrol_index + 1) % patrol_points.size()
		return
	_move_towards(target, MOVE_SPEED)


func _move_towards(target: Vector3, speed: float) -> void:
	var direction := target - global_position
	direction.y = 0
	if direction.length_squared() < 0.05:
		velocity.x = 0
		velocity.z = 0
		return
	direction = direction.normalized()
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	look_at(global_position + direction, Vector3.UP)


func _combat(_delta: float, distance: float, can_see: bool) -> void:
	if not can_see:
		if distance < 18:
			_move_towards(last_seen_position, ALERT_SPEED)
			return
		state = State.INVESTIGATE
		return

	var to_player := player.global_position - global_position
	to_player.y = 0
	if to_player.length_squared() > 0.01:
		look_at(global_position + to_player.normalized(), Vector3.UP)
	if distance > 10.0:
		_move_towards(player.global_position, ALERT_SPEED)
	elif distance < 3.5:
		_move_towards(global_position - to_player.normalized() * 4.0, ALERT_SPEED)
	else:
		velocity.x = 0
		velocity.z = 0
		if attack_cooldown <= 0:
			attack_cooldown = randf_range(1.0, 1.8)
			var accuracy := clampf(distance / 18.0, 0.25, 0.7)
			if randf() > accuracy:
				player.take_damage(randi_range(5, 10))


func take_hit() -> void:
	if is_disabled:
		return
	health -= 1
	state = State.COMBAT
	last_seen_position = player.global_position
	if health <= 0:
		if randf() < 0.35:
			_surrender()
		else:
			_disable()


func _disable() -> void:
	is_disabled = true
	remove_from_group("opponents")
	body_material.albedo_color = Color(0.2, 0.55, 0.48)
	name_label.text = "NEUTRALIZADO"
	name_label.modulate = Color(0.45, 0.8, 0.65)
	rotation.z = deg_to_rad(82)


func _surrender() -> void:
	state = State.SURRENDERED
	is_disabled = true
	remove_from_group("opponents")
	body_material.albedo_color = Color(0.42, 0.56, 0.72)
	name_label.text = "RENDIDO"
	name_label.modulate = Color(0.52, 0.72, 1.0)
	rotation.z = deg_to_rad(82)
