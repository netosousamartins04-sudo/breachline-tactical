extends StaticBody3D

var secured := false
var case_material: StandardMaterial3D
var label: Label3D


func _ready() -> void:
	add_to_group("evidence")
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.0, 0.45, 0.7)
	collision.shape = shape
	add_child(collision)

	case_material = StandardMaterial3D.new()
	case_material.albedo_color = Color(0.15, 0.2, 0.18)
	var case_mesh := MeshInstance3D.new()
	var case_shape := BoxMesh.new()
	case_shape.size = Vector3(1.0, 0.45, 0.7)
	case_mesh.mesh = case_shape
	case_mesh.material_override = case_material
	add_child(case_mesh)

	var screen := MeshInstance3D.new()
	var screen_shape := BoxMesh.new()
	screen_shape.size = Vector3(0.46, 0.03, 0.3)
	screen.mesh = screen_shape
	screen.position = Vector3(0, 0.25, 0)
	var screen_material := StandardMaterial3D.new()
	screen_material.albedo_color = Color(0.29, 0.72, 0.56)
	screen_material.emission_enabled = true
	screen_material.emission = Color(0.18, 0.55, 0.36)
	screen_material.emission_energy_multiplier = 1.2
	screen.material_override = screen_material
	add_child(screen)

	label = Label3D.new()
	label.text = "EVIDÊNCIA"
	label.position = Vector3(0, 0.72, 0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = Color(0.58, 0.9, 0.7)
	label.font_size = 22
	add_child(label)


func secure() -> bool:
	if secured:
		return false
	secured = true
	remove_from_group("evidence")
	label.text = "COLETADA"
	label.modulate = Color(0.55, 0.85, 1.0)
	case_material.albedo_color = Color(0.25, 0.36, 0.43)
	return true
