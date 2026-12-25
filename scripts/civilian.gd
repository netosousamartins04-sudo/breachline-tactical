extends CharacterBody3D

const GRAVITY := 18.0

var rescued := false
var player: CharacterBody3D
var material: StandardMaterial3D
var label: Label3D
var player_near_check := 0.0


func _ready() -> void:
	add_to_group("civilians")
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.65
	var collision := CollisionShape3D.new()
	collision.shape = capsule
	add_child(collision)

	material = StandardMaterial3D.new()
	material.albedo_color = Color(0.78, 0.72, 0.58)
	var mesh_instance := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.34
	mesh.height = 1.65
	mesh_instance.mesh = mesh
	mesh_instance.material_override = material
	add_child(mesh_instance)

	label = Label3D.new()
	label.text = "REFÉM"
	label.position = Vector3(0, 1.35, 0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = Color(0.92, 0.86, 0.55)
	label.font_size = 22
	add_child(label)
	player = get_tree().get_first_node_in_group("player") as CharacterBody3D


func _physics_process(delta: float) -> void:
	if rescued or not is_instance_valid(player):
		return
	player_near_check -= delta
	if player_near_check > 0:
		return
	player_near_check = 0.25
	if global_position.distance_to(player.global_position) < 1.8:
		rescued = true
		remove_from_group("civilians")
		label.text = "PROTEGIDO"
		label.modulate = Color(0.48, 0.86, 0.62)
		material.albedo_color = Color(0.35, 0.66, 0.48)
