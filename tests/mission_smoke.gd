extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var mission: Variant = load("res://main.tscn").instantiate()
	root.add_child(mission)
	current_scene = mission
	await process_frame

	assert(mission.opponents.size() == 8)
	assert(mission.civilians.size() == 3)
	assert(not mission.evidence.secured)
	assert(mission.ambience_player.stream != null)
	var route: Array[Vector3] = mission.find_path(Vector3(0, 1, 15), Vector3(0, 1, -14))
	assert(route.size() > 2)
	for waypoint in route:
		assert(not mission.navigation_grid.is_point_solid(mission._world_to_navigation_id(waypoint)))

	var player = mission.player
	assert(player.ammo == 30)
	player.rifle_ammo = 21
	player.pistol_ammo = 8
	player._switch_weapon(1)
	assert(player.ammo == 8)
	player._switch_weapon(0)
	assert(player.ammo == 21)
	assert(player.flashbangs == 2)
	player._throw_flashbang()
	assert(player.flashbangs == 1)

	var opponent = mission.opponents[0]
	opponent.health = 2
	assert(opponent.command_to_surrender())
	assert(not opponent.is_disabled)
	assert(opponent.restrain())
	assert(opponent.is_restrained)
	var flashed_opponent = mission.opponents[1]
	flashed_opponent.apply_flash(2.0)
	assert(flashed_opponent.stun_timer == 2.0)
	assert(flashed_opponent.state == flashed_opponent.State.INVESTIGATE)

	var civilian = mission.civilians[0]
	civilian.rescue()
	assert(civilian.rescued)
	assert(not civilian.injured)

	player.take_damage(10)
	assert(player.health == 90)
	assert(player.damage_flash > 0)
	assert(mission._mission_score(1, 0, 1, 0, true) > mission._mission_score(0, 1, 0, 1, false))
	mission._toggle_pause()
	assert(mission.paused)
	mission._toggle_pause()
	assert(not mission.paused)

	for other in mission.opponents:
		if other != opponent:
			other.is_disabled = true
	for person in mission.civilians:
		person.rescue()
	mission.evidence.secure()
	mission._process(0.016)
	assert(mission.finished)
	assert(mission.mission_success)
	assert(mission.restart_button.visible)
	assert(int(mission.campaign_config.get_value("records", "0", 0)) > 0)

	mission.ambience_player.stop()
	player.sfx_player.stop()
	player.footstep_player.stop()
	mission.queue_free()
	await process_frame
	await process_frame

	for stage in [1, 2]:
		set_meta("campaign_mission", stage)
		mission = load("res://main.tscn").instantiate()
		root.add_child(mission)
		current_scene = mission
		await process_frame
		assert(mission.mission_index == stage)
		assert(mission.opponents.size() == 8)
		var operation_route: Array[Vector3] = mission.find_path(
			mission.player.global_position, mission.evidence.global_position
		)
		assert(operation_route.size() > 1)
		mission.ambience_player.stop()
		mission.queue_free()
		await process_frame
		await process_frame

	await create_timer(1.2).timeout
	quit(0)
