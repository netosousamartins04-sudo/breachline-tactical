extends CharacterBody3D

const MAX_AMMO := 30
const WALK_SPEED := 4.2
const SPRINT_SPEED := 7.0
const CROUCH_SPEED := 2.2
const GRAVITY := 18.0
const FIRE_INTERVAL := 0.11
const MAX_HEALTH := 100
const MAX_RESERVE := 180

var health := MAX_HEALTH
var ammo := MAX_AMMO
var reserve_ammo := MAX_RESERVE
var fire_timer := 0.0
var reload_timer := 0.0
var is_crouching := false
var flashlight_enabled := true
var is_aiming := false
var camera: Camera3D
var flashlight: SpotLight3D
var muzzle_flash: OmniLight3D
var player_collision: CollisionShape3D
var recoil := 0.0
var damage_flash := 0.0
var damage_overlay: ColorRect
var rounds_fired := 0
var hits := 0
var inappropriate_hits := 0


func _ready() -> void:
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.8
	player_collision = CollisionShape3D.new()
	player_collision.shape = capsule
	add_child(player_collision)

	camera = Camera3D.new()
	camera.position = Vector3(0, 0.62, 0)
	camera.current = true
	add_child(camera)

	var feedback_layer := CanvasLayer.new()
	feedback_layer.layer = 1
	add_child(feedback_layer)
	damage_overlay = ColorRect.new()
	damage_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	damage_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	damage_overlay.color = Color(0.65, 0.04, 0.025, 0)
	feedback_layer.add_child(damage_overlay)

	flashlight = SpotLight3D.new()
	flashlight.position = Vector3(0.12, -0.08, -0.18)
	flashlight.rotation = Vector3(0, 0, 0)
	flashlight.spot_range = 28
	flashlight.spot_angle = 28
	flashlight.light_energy = 3.0
	flashlight.light_color = Color(0.78, 0.88, 1.0)
	camera.add_child(flashlight)

	muzzle_flash = OmniLight3D.new()
	muzzle_flash.position = Vector3(0.18, -0.12, -0.7)
	muzzle_flash.light_energy = 0
	muzzle_flash.omni_range = 2.5
	camera.add_child(muzzle_flash)

	if not OS.has_feature("mobile"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	fire_timer = maxf(0.0, fire_timer - delta)
	reload_timer = maxf(0.0, reload_timer - delta)
	damage_flash = maxf(0.0, damage_flash - delta * 1.8)
	damage_overlay.color = Color(0.65, 0.04, 0.025, maxf(damage_flash, (1.0 - float(health) / MAX_HEALTH) * 0.22))
	recoil = lerpf(recoil, 0.0, delta * 12.0)
	camera.rotation.x = clampf(camera.rotation.x + recoil * delta, -1.3, 1.3)
	is_aiming = Input.is_action_pressed("aim")
	camera.fov = move_toward(camera.fov, 52.0 if is_aiming else 78.0, delta * 65.0)

	var input_vector := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_vector.x, 0, input_vector.y)).normalized()
	is_crouching = Input.is_action_pressed("crouch")
	var speed := WALK_SPEED
	if Input.is_action_pressed("sprint") and not is_crouching:
		speed = SPRINT_SPEED
	elif is_crouching:
		speed = CROUCH_SPEED
	(player_collision.shape as CapsuleShape3D).height = 1.25 if is_crouching else 1.8
	camera.position.y = move_toward(camera.position.y, 0.25 if is_crouching else 0.62, delta * 1.6)
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0
	move_and_slide()

	if Input.is_action_just_pressed("reload") and ammo < MAX_AMMO and reload_timer <= 0:
		_reload()
	if Input.is_action_just_pressed("flashlight"):
		flashlight_enabled = not flashlight_enabled
		flashlight.visible = flashlight_enabled
	if Input.is_action_just_pressed("interact"):
		_interact()
	if Input.is_action_just_pressed("command"):
		_command()
	if Input.is_action_pressed("fire") and fire_timer <= 0 and reload_timer <= 0:
		_fire()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenDrag:
		if event.position.x > get_viewport().get_visible_rect().size.x * 0.4:
			_look(event.relative)
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look(event.relative)
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _look(relative: Vector2) -> void:
	rotate_y(-relative.x * 0.0035)
	camera.rotation.x = clampf(camera.rotation.x - relative.y * 0.0035, -1.3, 1.3)


func _fire() -> void:
	fire_timer = FIRE_INTERVAL
	if ammo <= 0:
		if reload_timer <= 0:
			_reload()
		return
	ammo -= 1
	rounds_fired += 1
	recoil = -0.009 if is_aiming else -0.022
	muzzle_flash.light_energy = 8
	get_tree().create_timer(0.035).timeout.connect(func(): muzzle_flash.light_energy = 0)
	var start := camera.global_position
	var spread := 0.002 if is_aiming else 0.009
	if velocity.length() > WALK_SPEED:
		spread *= 2.0
	elif is_crouching:
		spread *= 0.7
	var basis := camera.global_transform.basis
	var direction := (-basis.z + basis.x * randf_range(-spread, spread) + basis.y * randf_range(-spread, spread)).normalized()
	var finish := start + direction * 55.0
	var query := PhysicsRayQueryParameters3D.create(start, finish)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		if hit.collider.is_in_group("opponents") and hit.collider.has_method("take_hit"):
			if hit.collider.take_hit():
				hits += 1
			else:
				inappropriate_hits += 1
		elif hit.collider.is_in_group("civilians") and hit.collider.has_method("take_hit"):
			if hit.collider.take_hit():
				inappropriate_hits += 1


func _interact() -> void:
	var target := _get_look_target(2.8)
	if target == null:
		return
	if target.is_in_group("civilians") and target.has_method("rescue"):
		target.rescue()
	elif target.is_in_group("opponents") and target.has_method("restrain"):
		if target.restrain():
			return


func _command() -> void:
	var target := _get_look_target(14.0)
	if target != null and target.is_in_group("opponents") and target.has_method("command_to_surrender"):
		target.command_to_surrender()


func _get_look_target(max_distance: float) -> Node:
	var start := camera.global_position
	var finish := start + (-camera.global_transform.basis.z * max_distance)
	var query := PhysicsRayQueryParameters3D.create(start, finish)
	query.exclude = [get_rid()]
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	if result.is_empty():
		return null
	return result.collider


func _reload() -> void:
	if ammo >= MAX_AMMO or reserve_ammo <= 0:
		return
	reload_timer = 1.8
	get_tree().create_timer(1.8).timeout.connect(_finish_reload)


func _finish_reload() -> void:
	if reload_timer > 0.1:
		return
	var needed := MAX_AMMO - ammo
	var transferred := mini(needed, reserve_ammo)
	ammo += transferred
	reserve_ammo -= transferred


func take_damage(amount: int) -> void:
	health = maxi(0, health - amount)
	damage_flash = 0.55
