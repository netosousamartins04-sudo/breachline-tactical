extends CharacterBody3D

const MAX_AMMO := 12
const WALK_SPEED := 4.5
const GRAVITY := 18.0
const FIRE_INTERVAL := 0.24
const MAX_HEALTH := 100

var health := MAX_HEALTH
var ammo := MAX_AMMO
var fire_timer := 0.0
var reload_timer := 0.0
var camera: Camera3D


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

	if not OS.has_feature("mobile"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	fire_timer = maxf(0.0, fire_timer - delta)
	reload_timer = maxf(0.0, reload_timer - delta)

	var input_vector := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_vector.x, 0, input_vector.y)).normalized()
	velocity.x = direction.x * WALK_SPEED
	velocity.z = direction.z * WALK_SPEED
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0
	move_and_slide()

	if Input.is_action_just_pressed("reload") and ammo < MAX_AMMO and reload_timer <= 0:
		reload_timer = 1.0
		ammo = MAX_AMMO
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
		return
	ammo -= 1
	var start := camera.global_position
	var finish := start + (-camera.global_transform.basis.z * 45.0)
	var query := PhysicsRayQueryParameters3D.create(start, finish)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty() and hit.collider.has_method("take_hit"):
		hit.collider.take_hit()


func take_damage(amount: int) -> void:
	health = maxi(0, health - amount)
