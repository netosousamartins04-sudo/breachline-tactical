extends RigidBody3D

const DETONATION_DELAY := 1.1
const EFFECT_RADIUS := 8.0
const STUN_DURATION := 4.0
const FLASH_SOUND = preload("res://assets/audio/flashbang.wav")

var fuse := DETONATION_DELAY
var detonated := false


func _ready() -> void:
	var collision := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.12
	collision.shape = shape
	add_child(collision)

	var shell := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.12
	mesh.height = 0.24
	shell.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.75, 0.78, 0.67)
	material.metallic = 0.45
	shell.material_override = material
	add_child(shell)


func _physics_process(delta: float) -> void:
	fuse -= delta
	if fuse <= 0 and not detonated:
		_detonate()


func _detonate() -> void:
	detonated = true
	var space := get_world_3d().direct_space_state
	for target in get_tree().get_nodes_in_group("opponents"):
		if not target.has_method("apply_flash") or global_position.distance_to(target.global_position) > EFFECT_RADIUS:
			continue
		var start := global_position + Vector3.UP * 0.2
		var finish: Vector3 = target.global_position + Vector3.UP * 0.7
		var query := PhysicsRayQueryParameters3D.create(start, finish)
		query.exclude = [get_rid()]
		var result := space.intersect_ray(query)
		if result.is_empty() or result.collider == target:
			target.apply_flash(STUN_DURATION)

	var flash := OmniLight3D.new()
	flash.position = global_position
	flash.light_color = Color(0.82, 0.91, 1.0)
	flash.light_energy = 10
	flash.omni_range = EFFECT_RADIUS * 1.5
	get_tree().current_scene.add_child(flash)
	var sound := AudioStreamPlayer.new()
	sound.stream = FLASH_SOUND
	sound.volume_db = -8
	get_tree().current_scene.add_child(sound)
	sound.play()
	var tween := flash.create_tween()
	tween.tween_property(flash, "light_energy", 0.0, 0.45)
	tween.tween_callback(flash.queue_free)
	get_tree().create_timer(1.0).timeout.connect(sound.queue_free)
	queue_free()
