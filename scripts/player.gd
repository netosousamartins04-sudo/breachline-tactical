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
var camera: Camera3D
var flashlight: SpotLight3D
var muzzle_flash: OmniLight3D
var streak: MeshInstance3D
var recoil := 0.0


func _ready() -> void:
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.8
	var collision := CollisionShape3D.new()
	collision.shape = capsule
	add_child(collision)

	camera = Camera3D.new()
	camera.position = Vector3(0, 0.62, 0)
	camera.current = true
	add_child(camera)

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
	recoil = lerpf(recoil, 0.0, delta * 12.0)
	camera.rotation.x = clampf(camera.rotation.x + recoil * delta, -1.3, 1.3)

	var input_vector := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_vector.x, 0, input_vector.y)).normalized()
	is_crouching = Input.is_action_pressed("crouch")
	var speed := WALK_SPEED
	if Input.is_action_pressed("sprint") and not is_crouching:
		speed = SPRINT_SPEED
	elif is_crouching:
		speed = CROUCH_SPEED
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
	recoil = -0.018
	muzzle_flash.light_energy = 8
	get_tree().create_timer(0.035).timeout.connect(func(): muzzle_flash.light_energy = 0)
	var start := camera.global_position
	var direction := -camera.global_transform.basis.z
	var finish := start + direction * 55.0
	var query := PhysicsRayQueryParameters3D.create(start, finish)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty() and hit.collider.has_method("take_hit"):
		hit.collider.take_hit()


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
