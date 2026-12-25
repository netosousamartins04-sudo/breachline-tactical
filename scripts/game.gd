extends Node3D

const PlayerScript = preload("res://scripts/player.gd")
const OpponentScript = preload("res://scripts/opponent.gd")
const CivilianScript = preload("res://scripts/civilian.gd")
const EvidenceScript = preload("res://scripts/evidence.gd")
const AMBIENCE_STREAM = preload("res://assets/audio/facility_ambience.wav")

var player: CharacterBody3D
var opponents: Array[CharacterBody3D] = []
var civilians: Array[CharacterBody3D] = []
var evidence: StaticBody3D
var status_label: Label
var objective_label: Label
var instruction_label: Label
var crosshair: Control
var restart_button: Button
var pause_label: Label
var paused := false
var finished := false
var mission_success := false
var mission_index := 0
var navigation_grid := AStarGrid2D.new()
var ambience_player: AudioStreamPlayer
var campaign_config := ConfigFile.new()
const MISSION_NAMES := ["CENTRAL DE COMUNICAÇÕES", "DEPÓSITO FERROVIÁRIO", "RESIDENCIAL NOVA ESPERANÇA"]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var load_error := campaign_config.load("user://campaign.cfg")
	if load_error != OK and load_error != ERR_FILE_NOT_FOUND:
		push_error("Não foi possível carregar o progresso da campanha: %s" % error_string(load_error))
	var saved_mission := int(campaign_config.get_value("campaign", "selected", 0))
	mission_index = posmod(int(get_tree().get_meta("campaign_mission", saved_mission)), MISSION_NAMES.size())
	_build_environment()
	_build_navigation()
	_build_map()
	_spawn_player()
	_spawn_opponents()
	_spawn_civilians()
	_spawn_evidence()
	_build_hud()


func _process(_delta: float) -> void:
	if player == null:
		return
	if Input.is_action_just_pressed("pause") and not finished:
		_toggle_pause()
	if paused:
		return
	if finished:
		if Input.is_action_just_pressed("restart"):
			get_tree().reload_current_scene()
		return
	crosshair.queue_redraw()
	var remaining := 0
	var restrained := 0
	var neutralized := 0
	for opponent in opponents:
		if is_instance_valid(opponent) and not opponent.is_disabled and not opponent.is_restrained:
			remaining += 1
		elif is_instance_valid(opponent) and opponent.is_restrained:
			restrained += 1
		elif is_instance_valid(opponent):
			neutralized += 1
	if player.health <= 0:
		finished = true
	var rescued := 0
	var injured := 0
	for civilian in civilians:
		if is_instance_valid(civilian) and civilian.rescued and not civilian.injured:
			rescued += 1
		elif is_instance_valid(civilian) and civilian.injured:
			injured += 1
	var evidence_secured: bool = bool(evidence.get("secured"))
	if remaining == 0 and rescued + injured == civilians.size() and evidence_secured:
		finished = true
	if finished:
		_show_results(rescued, injured, restrained, neutralized, evidence_secured)
		return
	status_label.text = "VITALIDADE %d  |  %s %d/%d  |  RESERVA %d  |  FLASH %d  |  PONTOS %d" % [
		player.health, player.weapon_name, player.ammo, player.max_ammo, player.reserve_ammo, player.flashbangs, _mission_score(rescued, injured, restrained, neutralized, evidence_secured)
	]
	objective_label.text = "OBJETIVOS  |  AMEAÇAS %d  |  CIVIS %d/%d  |  EVIDÊNCIA %s  |  FERIDOS %d" % [
		remaining, rescued, civilians.size(), "SIM" if evidence_secured else "NÃO", injured
	]


func _mission_score(rescued: int, injured: int, restrained: int, neutralized: int, evidence_secured: bool) -> int:
	var score := 1000 + rescued * 250 + restrained * 250 + (250 if evidence_secured else 0)
	score -= injured * 1000
	score -= neutralized * 50
	score -= player.rounds_fired * 3
	score -= (player.MAX_HEALTH - player.health) * 4
	score -= player.inappropriate_hits * 500
	return maxi(0, score)


func _show_results(rescued: int, injured: int, restrained: int, neutralized: int, evidence_secured: bool) -> void:
	player.set_physics_process(false)
	if not OS.has_feature("mobile"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var score := _mission_score(rescued, injured, restrained, neutralized, evidence_secured)
	var accuracy := 0
	if player.rounds_fired > 0:
		accuracy = roundi(float(player.hits) / float(player.rounds_fired) * 100.0)
	var grade := "C"
	if score >= 1700:
		grade = "S"
	elif score >= 1400:
		grade = "A"
	elif score >= 1100:
		grade = "B"
	var record_key := str(mission_index)
	var best_score := int(campaign_config.get_value("records", record_key, 0))
	if score > best_score:
		best_score = score
		campaign_config.set_value("records", record_key, best_score)
		_save_campaign()
	mission_success = player.health > 0 and injured == 0
	status_label.text = "OPERAÇÃO CONCLUÍDA" if mission_success else "OPERAÇÃO ENCERRADA"
	objective_label.text = "NOTA %s  |  PONTOS %d  |  RECORDE %d  |  PRECISÃO %d%%  |  ALGEMADOS %d  |  CIVIS %d/%d  |  EVIDÊNCIA %s  |  FERIDOS %d" % [
		grade, score, best_score, accuracy, restrained, rescued, civilians.size(), "SIM" if evidence_secured else "NÃO", injured
	]
	instruction_label.text = "OPERAÇÃO: %s  ·  %s" % [
		MISSION_NAMES[mission_index],
		"Próxima operação disponível" if mission_success else "Tente novamente"
	]
	restart_button.text = "PRÓXIMA OPERAÇÃO" if mission_success and mission_index < MISSION_NAMES.size() - 1 \
		else ("REINICIAR CAMPANHA" if mission_success else "TENTAR NOVAMENTE")
	restart_button.visible = true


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

	ambience_player = AudioStreamPlayer.new()
	ambience_player.stream = AMBIENCE_STREAM.duplicate()
	(ambience_player.stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	ambience_player.volume_db = -24
	add_child(ambience_player)
	ambience_player.play()


func _build_map() -> void:
	match mission_index:
		1:
			_build_warehouse_map()
		2:
			_build_residential_map()
		_:
			_build_communications_map()


func _build_communications_map() -> void:
	_add_box("Facility floor", Vector3(0, -0.25, 0), Vector3(48, 0.5, 36), Color(0.16, 0.19, 0.18))
	var wall := Color(0.31, 0.36, 0.37)
	for z in [-18.0, 18.0]:
		_add_box("Outer wall", Vector3(0, 1.5, z), Vector3(48, 3, 0.5), wall)
	for x in [-24.0, 24.0]:
		_add_box("Outer wall", Vector3(x, 1.5, 0), Vector3(0.5, 3, 36), wall)

	var cover := Color(0.38, 0.34, 0.27)
	# Central hall and room partitions.
	_add_box("West partition", Vector3(-12, 1.5, -4), Vector3(0.5, 3, 12), wall)
	_add_box("West partition", Vector3(-12, 1.5, 12), Vector3(0.5, 3, 10), wall)
	_add_box("East partition", Vector3(12, 1.5, -12), Vector3(0.5, 3, 10), wall)
	_add_box("East partition", Vector3(12, 1.5, 2), Vector3(0.5, 3, 10), wall)
	_add_box("North partition", Vector3(-8, 1.5, -5), Vector3(8, 3, 0.5), wall)
	_add_box("North partition", Vector3(7, 1.5, -5), Vector3(10, 3, 0.5), wall)
	_add_box("South partition", Vector3(-18, 1.5, 8), Vector3(12, 3, 0.5), wall)
	_add_box("South partition", Vector3(18, 1.5, 8), Vector3(12, 3, 0.5), wall)
	_add_box("Office wall", Vector3(-7, 1.5, 12), Vector3(10, 3, 0.5), wall)
	_add_box("Office wall", Vector3(7, 1.5, 12), Vector3(10, 3, 0.5), wall)

	_add_room_sign("RECEPÇÃO", Vector3(-18, 2.9, 17), 0)
	_add_room_sign("CORREDOR", Vector3(0, 2.9, 1), 0)
	_add_room_sign("ESCRITÓRIOS", Vector3(18, 2.9, -11), 0)

	for position in [
		Vector3(-18, 0.7, 12), Vector3(-15, 0.7, 12),
		Vector3(-8, 0.7, 5), Vector3(8, 0.7, 5),
		Vector3(17, 0.7, 1), Vector3(20, 0.7, -5),
		Vector3(-6, 0.7, -9), Vector3(6, 0.7, -13),
	]:
		_add_box("Cover", position, Vector3(2.4, 1.4, 0.7), cover)
	for position in [
		Vector3(-20, 0.7, -9), Vector3(-18, 0.7, -9),
		Vector3(20, 0.7, 12), Vector3(18, 0.7, 12),
		Vector3(-4, 0.7, 14), Vector3(4, 0.7, 14),
	]:
		_add_box("Supply crate", position, Vector3(1.4, 1.4, 1.4), Color(0.25, 0.32, 0.27))

	_add_lamp(Vector3(-20, 2.8, 14), Color(0.88, 0.82, 0.58))
	_add_lamp(Vector3(0, 2.8, 10), Color(0.88, 0.82, 0.58))
	_add_lamp(Vector3(20, 2.8, -12), Color(0.88, 0.82, 0.58))


func _build_warehouse_map() -> void:
	_add_box("Facility floor", Vector3(0, -0.25, 0), Vector3(48, 0.5, 36), Color(0.19, 0.2, 0.18))
	var wall := Color(0.25, 0.31, 0.3)
	var container := Color(0.28, 0.38, 0.35)
	for z in [-18.0, 18.0]:
		_add_box("Outer wall", Vector3(0, 1.5, z), Vector3(48, 3, 0.5), wall)
	for x in [-24.0, 24.0]:
		_add_box("Outer wall", Vector3(x, 1.5, 0), Vector3(0.5, 3, 36), wall)

	_add_room_sign("DEPÓSITO FERROVIÁRIO", Vector3(-7, 2.9, 16), 0)
	_add_room_sign("PLATAFORMA DE CARGA", Vector3(10, 2.9, -16), 0)
	for placement in [
		[Vector3(-16, 1.5, -10), Vector3(4, 3, 11)],
		[Vector3(-16, 1.5, 8), Vector3(4, 3, 12)],
		[Vector3(-7, 1.5, -14), Vector3(4, 3, 8)],
		[Vector3(-7, 1.5, 0), Vector3(4, 3, 11)],
		[Vector3(-7, 1.5, 14), Vector3(4, 3, 7)],
		[Vector3(3, 1.5, -10), Vector3(4, 3, 12)],
		[Vector3(3, 1.5, 8), Vector3(4, 3, 11)],
		[Vector3(14, 1.5, -14), Vector3(4, 3, 7)],
		[Vector3(14, 1.5, -1), Vector3(4, 3, 10)],
		[Vector3(14, 1.5, 14), Vector3(4, 3, 7)],
	]:
		_add_box("Shipping container", placement[0], placement[1], container)
	_add_box("Loading dock", Vector3(0, 0.6, 16), Vector3(8, 1.2, 2), Color(0.42, 0.39, 0.29))
	_add_lamp(Vector3(-19, 2.8, -15), Color(0.78, 0.88, 0.72))
	_add_lamp(Vector3(0, 2.8, 0), Color(0.88, 0.72, 0.45))
	_add_lamp(Vector3(19, 2.8, 15), Color(0.78, 0.88, 0.72))


func _build_residential_map() -> void:
	_add_box("Facility floor", Vector3(0, -0.25, 0), Vector3(48, 0.5, 36), Color(0.21, 0.19, 0.18))
	var wall := Color(0.43, 0.4, 0.35)
	var furniture := Color(0.36, 0.29, 0.23)
	for z in [-18.0, 18.0]:
		_add_box("Outer wall", Vector3(0, 1.5, z), Vector3(48, 3, 0.5), wall)
	for x in [-24.0, 24.0]:
		_add_box("Outer wall", Vector3(x, 1.5, 0), Vector3(0.5, 3, 36), wall)

	_add_room_sign("RESIDENCIAL NOVA ESPERANÇA", Vector3(-8, 2.9, 16), 0)
	_add_room_sign("ESCADA B", Vector3(16, 2.9, -15), 0)
	for placement in [
		[Vector3(-14, 1.5, -8), Vector3(0.5, 3, 17)],
		[Vector3(-14, 1.5, 13), Vector3(0.5, 3, 7)],
		[Vector3(0, 1.5, -12), Vector3(0.5, 3, 12)],
		[Vector3(0, 1.5, 5), Vector3(0.5, 3, 15)],
		[Vector3(14, 1.5, -7), Vector3(0.5, 3, 13)],
		[Vector3(14, 1.5, 8), Vector3(0.5, 3, 10)],
		[Vector3(-8, 1.5, -6), Vector3(8, 3, 0.5)],
		[Vector3(8, 1.5, -6), Vector3(8, 3, 0.5)],
		[Vector3(-8, 1.5, 8), Vector3(8, 3, 0.5)],
		[Vector3(8, 1.5, 8), Vector3(8, 3, 0.5)],
	]:
		_add_box("Apartment partition", placement[0], placement[1], wall)
	for position in [
		Vector3(-19, 0.55, 12), Vector3(-4, 0.55, 12),
		Vector3(9, 0.55, 13), Vector3(19, 0.55, 3),
		Vector3(-19, 0.55, -12), Vector3(5, 0.55, -14),
	]:
		_add_box("Residential furniture", position, Vector3(2.5, 1.1, 1.2), furniture)
	_add_lamp(Vector3(-19, 2.8, 14), Color(0.92, 0.72, 0.52))
	_add_lamp(Vector3(0, 2.8, 0), Color(0.82, 0.86, 0.69))
	_add_lamp(Vector3(19, 2.8, -14), Color(0.92, 0.72, 0.52))


func _build_navigation() -> void:
	navigation_grid.region = Rect2i(0, 0, 24, 18)
	navigation_grid.cell_size = Vector2(2, 2)
	navigation_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	navigation_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	navigation_grid.update()


func _world_to_navigation_id(position: Vector3) -> Vector2i:
	return Vector2i(
		clampi(roundi((position.x + 23.0) / 2.0), 0, 23),
		clampi(roundi((position.z + 17.0) / 2.0), 0, 17)
	)


func find_path(start: Vector3, destination: Vector3) -> Array[Vector3]:
	var start_id := _nearest_walkable_id(_world_to_navigation_id(start))
	var end_id := _nearest_walkable_id(_world_to_navigation_id(destination))
	if start_id == end_id:
		return [destination]
	var ids: Array[Vector2i] = navigation_grid.get_id_path(start_id, end_id, true)
	var path: Array[Vector3] = []
	for id in ids:
		path.append(Vector3(id.x * 2.0 - 23.0, destination.y, id.y * 2.0 - 17.0))
	if path.is_empty():
		path.append(destination)
	else:
		path[path.size() - 1] = destination
	return path


func _nearest_walkable_id(origin: Vector2i) -> Vector2i:
	if not navigation_grid.is_point_solid(origin):
		return origin
	for radius in range(1, 7):
		for x in range(-radius, radius + 1):
			for y in range(-radius, radius + 1):
				if absi(x) != radius and absi(y) != radius:
					continue
				var candidate := origin + Vector2i(x, y)
				if navigation_grid.region.has_point(candidate) and not navigation_grid.is_point_solid(candidate):
					return candidate
	return origin


func _add_room_sign(text: String, position: Vector3, rotation_y: float) -> void:
	var label := Label3D.new()
	label.text = text
	label.position = position
	label.rotation_degrees.y = rotation_y
	label.modulate = Color(0.68, 0.82, 0.74)
	label.font_size = 26
	add_child(label)


func _add_lamp(position: Vector3, color: Color) -> void:
	var light := OmniLight3D.new()
	light.position = position
	light.light_color = color
	light.light_energy = 1.2
	light.omni_range = 8
	add_child(light)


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
	if label != "Facility floor":
		_mark_navigation_blocker(position, size)


func _mark_navigation_blocker(position: Vector3, size: Vector3) -> void:
	for x in range(24):
		for z in range(18):
			var center := Vector2(x * 2.0 - 23.0, z * 2.0 - 17.0)
			if absf(center.x - position.x) <= size.x * 0.5 + 0.6 \
			and absf(center.y - position.z) <= size.z * 0.5 + 0.6:
				navigation_grid.set_point_solid(Vector2i(x, z), true)


func _spawn_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Player"
	player.set_script(PlayerScript)
	player.position = Vector3(-2, 1, 13) if mission_index == 1 else Vector3(0, 1, 15)
	add_child(player)
	player.add_to_group("player")


func _spawn_opponents() -> void:
	var spawn_positions: Array[Vector3] = [
		Vector3(-18, 1, 13), Vector3(-8, 1, 10),
		Vector3(8, 1, 4), Vector3(18, 1, -7),
		Vector3(-17, 1, -12), Vector3(4, 1, -14),
		Vector3(17, 1, 14), Vector3(-4, 1, -4),
	]
	if mission_index == 1:
		spawn_positions = [
			Vector3(-20, 1, -14), Vector3(-10, 1, -12),
			Vector3(9, 1, -13), Vector3(20, 1, -9),
			Vector3(-20, 1, 11), Vector3(-10, 1, 12),
			Vector3(9, 1, 14), Vector3(20, 1, 12),
		]
	elif mission_index == 2:
		spawn_positions = [
			Vector3(-20, 1, -14), Vector3(-8, 1, -14),
			Vector3(8, 1, -14), Vector3(20, 1, -14),
			Vector3(-20, 1, 3), Vector3(-8, 1, 2),
			Vector3(8, 1, 3), Vector3(20, 1, 3),
		]
	for spawn_position in spawn_positions:
		var opponent := CharacterBody3D.new()
		opponent.set_script(OpponentScript)
		opponent.position = spawn_position
		add_child(opponent)
		opponents.append(opponent)


func _spawn_civilians() -> void:
	var spawn_positions: Array[Vector3] = [
		Vector3(-20, 1, 16), Vector3(20, 1, -12),
		Vector3(-6, 1, 15),
	]
	if mission_index == 1:
		spawn_positions = [Vector3(-20, 1, 1), Vector3(8, 1, -2), Vector3(20, 1, 5)]
	elif mission_index == 2:
		spawn_positions = [Vector3(-20, 1, 16), Vector3(-8, 1, 15), Vector3(20, 1, -12)]
	for spawn_position in spawn_positions:
		var civilian := CharacterBody3D.new()
		civilian.set_script(CivilianScript)
		civilian.position = spawn_position
		add_child(civilian)
		civilians.append(civilian)


func _spawn_evidence() -> void:
	evidence = StaticBody3D.new()
	evidence.set_script(EvidenceScript)
	if mission_index == 1:
		evidence.position = Vector3(20, 0.75, 2)
	elif mission_index == 2:
		evidence.position = Vector3(20, 0.75, -13)
	else:
		evidence.position = Vector3(21, 0.75, -13)
	add_child(evidence)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)

	status_label = Label.new()
	status_label.position = Vector2(20, 18)
	status_label.size = Vector2(900, 42)
	status_label.add_theme_font_size_override("font_size", 20)
	status_label.add_theme_color_override("font_color", Color(0.86, 0.93, 0.91))
	layer.add_child(status_label)

	objective_label = Label.new()
	objective_label.position = Vector2(20, 54)
	objective_label.size = Vector2(900, 36)
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective_label.add_theme_font_size_override("font_size", 15)
	objective_label.add_theme_color_override("font_color", Color(0.71, 0.84, 0.76))
	layer.add_child(objective_label)

	instruction_label = Label.new()
	instruction_label.position = Vector2(20, 88)
	instruction_label.size = Vector2(1050, 32)
	instruction_label.add_theme_font_size_override("font_size", 13)
	instruction_label.add_theme_color_override("font_color", Color(0.65, 0.73, 0.69))
	instruction_label.text = "Q: ORDENAR RENDIÇÃO  ·  E: ALGEMAR / PROTEGER / COLETAR EVIDÊNCIA"
	layer.add_child(instruction_label)

	pause_label = Label.new()
	pause_label.set_anchors_preset(Control.PRESET_CENTER)
	pause_label.position = Vector2(-170, -28)
	pause_label.size = Vector2(340, 56)
	pause_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_label.add_theme_font_size_override("font_size", 32)
	pause_label.add_theme_color_override("font_color", Color(0.92, 0.95, 0.9))
	pause_label.text = "PAUSADO  ·  ESC PARA VOLTAR"
	pause_label.visible = false
	layer.add_child(pause_label)

	crosshair = Control.new()
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.position = Vector2(-10, -10)
	crosshair.custom_minimum_size = Vector2(20, 20)
	crosshair.draw.connect(func():
		crosshair.draw_line(Vector2(10, 2), Vector2(10, 7), Color(0.83, 0.95, 0.88), 1)
		crosshair.draw_line(Vector2(10, 13), Vector2(10, 18), Color(0.83, 0.95, 0.88), 1)
		crosshair.draw_line(Vector2(2, 10), Vector2(7, 10), Color(0.83, 0.95, 0.88), 1)
		crosshair.draw_line(Vector2(13, 10), Vector2(18, 10), Color(0.83, 0.95, 0.88), 1)
	)
	layer.add_child(crosshair)

	_add_action_button(layer, "W", "move_forward", Vector2(78, -198), false)
	_add_action_button(layer, "A", "move_left", Vector2(16, -136), false)
	_add_action_button(layer, "S", "move_back", Vector2(78, -136), false)
	_add_action_button(layer, "D", "move_right", Vector2(140, -136), false)
	_add_action_button(layer, "FIRE", "fire", Vector2(-124, -92), true)
	_add_action_button(layer, "R", "reload", Vector2(-72, -166), true)
	_add_action_button(layer, "SPR", "sprint", Vector2(202, -136), false)
	_add_action_button(layer, "C", "crouch", Vector2(264, -136), false)
	_add_action_button(layer, "L", "flashlight", Vector2(-72, -228), true)
	_add_action_button(layer, "Q", "command", Vector2(-188, -92), true)
	_add_action_button(layer, "E", "interact", Vector2(-250, -92), true)
	_add_action_button(layer, "||", "pause", Vector2(-312, -92), true)
	_add_action_button(layer, "AIM", "aim", Vector2(-124, -166), true)
	_add_action_button(layer, "SWAP", "weapon_next", Vector2(-188, -166), true)
	_add_action_button(layer, "FLASH", "flashbang", Vector2(-250, -166), true)
	restart_button = Button.new()
	restart_button.text = "NOVA MISSÃO"
	restart_button.visible = false
	restart_button.focus_mode = Control.FOCUS_NONE
	restart_button.custom_minimum_size = Vector2(180, 56)
	restart_button.anchor_left = 0.5
	restart_button.anchor_right = 0.5
	restart_button.anchor_top = 0.5
	restart_button.anchor_bottom = 0.5
	restart_button.offset_left = -90
	restart_button.offset_right = 90
	restart_button.offset_top = 40
	restart_button.offset_bottom = 96
	restart_button.pressed.connect(_start_campaign_action)
	layer.add_child(restart_button)


func _add_action_button(layer: CanvasLayer, label: String, action: String, offset: Vector2, right_side: bool) -> void:
	var button := Button.new()
	button.text = label
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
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


func _toggle_pause() -> void:
	paused = not paused
	get_tree().paused = paused
	pause_label.visible = paused
	if not OS.has_feature("mobile"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED


func _start_campaign_action() -> void:
	if mission_success:
		var next_mission := (mission_index + 1) % MISSION_NAMES.size()
		get_tree().set_meta("campaign_mission", next_mission)
		campaign_config.set_value("campaign", "unlocked", maxi(
			int(campaign_config.get_value("campaign", "unlocked", 0)),
			mini(next_mission, MISSION_NAMES.size() - 1)
		))
		campaign_config.set_value("campaign", "selected", next_mission)
		_save_campaign()
	get_tree().paused = false
	get_tree().reload_current_scene()


func _save_campaign() -> void:
	var save_error := campaign_config.save("user://campaign.cfg")
	if save_error != OK:
		push_error("Não foi possível salvar o progresso da campanha: %s" % error_string(save_error))
