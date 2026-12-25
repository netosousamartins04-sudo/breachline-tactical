extends CharacterBody3D

var rescued := false
var injured := false
var material: StandardMaterial3D
var label: Label3D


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

func rescue() -> void:
	if rescued or injured:
		return
	rescued = true
	remove_from_group("civilians")
	label.text = "PROTEGIDO"
	label.modulate = Color(0.48, 0.86, 0.62)
	material.albedo_color = Color(0.35, 0.66, 0.48)


func take_hit() -> bool:
	if rescued or injured:
		return false
	injured = true
	remove_from_group("civilians")
	label.text = "FERIDO"
	label.modulate = Color(1.0, 0.25, 0.2)
	material.albedo_color = Color(0.55, 0.18, 0.17)
	return true
