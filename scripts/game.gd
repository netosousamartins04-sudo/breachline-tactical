extends Node3D

const PlayerScript = preload("res://scripts/player.gd")
const OpponentScript = preload("res://scripts/opponent.gd")

var player: CharacterBody3D
var opponents: Array[CharacterBody3D] = []
var status_label: Label
var finished := false


func _ready() -> void:
	_build_environment()
	_build_map()
	_spawn_player()
	_spawn_opponents()
	_build_hud()


func _process(_delta: float) -> void:
	if finished or player == null:
		return
	var remaining := 0
	for opponent in opponents:
		if is_instance_valid(opponent) and not opponent.is_disabled:
			remaining += 1
	if player.health <= 0:
		finished = true
		status_label.text = "MISSÃO ENCERRADA  |  Recarregue para tentar de novo"
	elif remaining == 0:
		finished = true
		status_label.text = "ÁREA SEGURA  |  Missão concluída"
	else:
		status_label.text = "VITALIDADE  %d     MUNIÇÃO  %d / %d     OPONENTES  %d" % [
			player.health, player.ammo, player.MAX_AMMO, remaining
		]


func _build_environment() -> void:
	var environment := WorldEnvironment.new()
	var world := Environment.new()
	world.background_mode = Environment.BG_SKY
	world.sky = Sky.new()
	world.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.ambient_light_color = Color(0.43, 0.49, 0.55)
	world.ambient_light_energy = 0.65
	environment.environment = world
	add_child(environment)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.light_energy = 1.1
	add_child(sun)


func _build_map() -> void:
	_add_box("Training floor", Vector3(0, -0.25, 0), Vector3(28, 0.5, 28), Color(0.18, 0.22, 0.23))
	var wall := Color(0.31, 0.36, 0.37)
	for z in [-14.0, 14.0]:
		_add_box("Outer wall", Vector3(0, 1.5, z), Vector3(28, 3, 0.5), wall)
	for x in [-14.0, 14.0]:
		_add_box("Outer wall", Vector3(x, 1.5, 0), Vector3(0.5, 3, 28), wall)

	var cover := Color(0.38, 0.34, 0.27)
	_add_box("Concrete cover", Vector3(-3.5, 0.65, -2.5), Vector3(3.2, 1.3, 0.7), cover)
	_add_box("Concrete cover", Vector3(3.5, 0.65, 1.5), Vector3(3.2, 1.3, 0.7), cover)
	_add_box("Training partition", Vector3(0, 1.4, -7), Vector3(0.5, 2.8, 7), wall)
	_add_box("Training partition", Vector3(-7, 1.4, 3), Vector3(6, 2.8, 0.5), wall)
	_add_box("Training partition", Vector3(7, 1.4, -1), Vector3(6, 2.8, 0.5), wall)
	_add_box("Supply crate", Vector3(-8, 0.7, -5), Vector3(1.4, 1.4, 1.4), Color(0.25, 0.32, 0.27))
	_add_box("Supply crate", Vector3(8, 0.7, 6), Vector3(1.4, 1.4, 1.4), Color(0.25, 0.32, 0.27))


func _add_box(label: String, position: Vector3, size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.name = label
	body.position = position
	add_child(body)

	var mesh_instance := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	mesh_instance.mesh = box_mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh_instance.material_override = material
	body.add_child(mesh_instance)

	var collision := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	collision.shape = box_shape
	body.add_child(collision)


func _spawn_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Player"
	player.set_script(PlayerScript)
	player.position = Vector3(0, 1, 10)
	add_child(player)
	player.add_to_group("player")


func _spawn_opponents() -> void:
	for spawn_position in [Vector3(-8, 1, -9), Vector3(8, 1, -9), Vector3(0, 1, -3)]:
		var opponent := CharacterBody3D.new()
		opponent.set_script(OpponentScript)
		opponent.position = spawn_position
		add_child(opponent)
		opponents.append(opponent)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	status_label = Label.new()
	status_label.position = Vector2(20, 18)
	status_label.size = Vector2(900, 42)
	status_label.add_theme_font_size_override("font_size", 20)
	status_label.add_theme_color_override("font_color", Color(0.86, 0.93, 0.91))
	layer.add_child(status_label)

	_add_action_button(layer, "W", "move_forward", Vector2(78, -198), false)
	_add_action_button(layer, "A", "move_left", Vector2(16, -136), false)
	_add_action_button(layer, "S", "move_back", Vector2(78, -136), false)
	_add_action_button(layer, "D", "move_right", Vector2(140, -136), false)
	_add_action_button(layer, "FIRE", "fire", Vector2(-124, -92), true)
	_add_action_button(layer, "R", "reload", Vector2(-72, -166), true)


func _add_action_button(layer: CanvasLayer, label: String, action: String, offset: Vector2, right_side: bool) -> void:
	var button := Button.new()
	button.text = label
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(56, 56)
	button.add_theme_font_size_override("font_size", 18)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.11, 0.13, 0.76)
	style.border_color = Color(0.49, 0.65, 0.61, 0.9)
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	button.add_theme_stylebox_override("normal", style)
	button.add_theme_stylebox_override("hover", style)
	button.add_theme_stylebox_override("pressed", style)
	button.anchor_left = 1.0 if right_side else 0.0
	button.anchor_right = 1.0 if right_side else 0.0
	button.anchor_top = 1.0
	button.anchor_bottom = 1.0
	button.offset_left = offset.x
	button.offset_top = offset.y
	button.offset_right = offset.x + 56
	button.offset_bottom = offset.y + 56
	button.button_down.connect(func(): Input.action_press(action))
	button.button_up.connect(func(): Input.action_release(action))
	layer.add_child(button)
