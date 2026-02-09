extends CharacterBody2D

@export var max_speed: float = 0.0
@export var accel: float = 1200.0
@export var brake: float = 2200.0
@export var coast: float = 700.0

@export var turn_rate: float = 3.2
@export var steer_response: float = 10.0

@export var exit_offset: Vector2 = Vector2(48, 0)     # où le joueur sort à côté
@export var exit_speed_limit: float = 25.0            # sortir seulement si presque arrêté

@onready var sprite: AnimatedSprite2D = $spriteVoiture
@onready var area: Area2D = $InteractArea

var speed_val: float = 0.0
var steer: float = 0.0

var driver: CharacterBody2D = null
var candidate: CharacterBody2D = null

func _ready() -> void:
	area.body_entered.connect(_on_body_entered)
	area.body_exited.connect(_on_body_exited)
	if sprite:
		sprite.play()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		if driver == null and candidate != null:
			_enter_vehicle(candidate)
		elif driver != null and absf(speed_val) <= exit_speed_limit:
			_exit_vehicle()

func _physics_process(delta: float) -> void:
	# Si personne ne conduit => la voiture ne répond pas
	if driver == null:
		velocity = Vector2.ZERO
		return

	# TES actions
	var throttle: float = Input.get_action_strength("walk_top")       # avancer
	var braking: float = Input.get_action_strength("walk_bottom")     # frein
	var steer_target: float = Input.get_action_strength("walk_right") - Input.get_action_strength("walk_left")

	steer = move_toward(steer, steer_target, steer_response * delta)

	# Vitesse
	if throttle > 0.0:
		speed_val = move_toward(speed_val, max_speed * throttle, accel * delta)
	elif braking > 0.0:
		speed_val = move_toward(speed_val, 0.0, brake * delta)
	else:
		speed_val = move_toward(speed_val, 0.0, coast * delta)

	# Tourne progressivement (plus tu vas vite, plus tu tournes)
	var speed_factor: float = clampf(absf(speed_val) / max_speed, 0.0, 1.0)
	rotation += steer * turn_rate * speed_factor * delta

	# Avance dans le sens "bottom" (avant = vers le bas du sprite)
	var forward: Vector2 = Vector2.DOWN.rotated(rotation)
	velocity = forward * speed_val
	move_and_slide()

	# Faire suivre le "driver" (pour la caméra du joueur)
	driver.global_position = global_position

	_update_anim(forward, absf(speed_val) > 5.0)

func _enter_vehicle(p: CharacterBody2D) -> void:
	driver = p
	candidate = null
	speed_val = 0.0
	velocity = Vector2.ZERO

	# Appelle Player.enter_vehicle(vehicle)
	if driver.has_method("enter_vehicle"):
		driver.call("enter_vehicle", self)

func _exit_vehicle() -> void:
	if driver == null:
		return

	var p: CharacterBody2D = driver
	driver = null
	speed_val = 0.0
	velocity = Vector2.ZERO

	var spawn_pos: Vector2 = global_position + exit_offset.rotated(rotation)

	# Appelle Player.exit_vehicle(spawn_pos)
	if p.has_method("exit_vehicle"):
		p.call("exit_vehicle", spawn_pos)

func _on_body_entered(body: Node) -> void:
	if driver != null:
		return
	if body is CharacterBody2D and body.is_in_group("player"):
		candidate = body as CharacterBody2D

func _on_body_exited(body: Node) -> void:
	if candidate != null and body == candidate:
		candidate = null

func _update_anim(forward: Vector2, moving: bool) -> void:
	if sprite == null or sprite.sprite_frames == null:
		return

	# Supporte plusieurs noms possibles (bottom/down/top/up)
	var base_tb: String = _dir_to_tb(forward)
	var base_ud: String = _tb_to_ud(base_tb)

	var wanted: String = ""
	if moving:
		wanted = _first_existing_anim([
			"drive_" + base_tb, "drive_" + base_ud,
			base_tb, base_ud,
			"default"
		])
	else:
		wanted = _first_existing_anim([
			"idle_" + base_tb, "idle_" + base_ud,
			"walk_" + base_tb, "walk_" + base_ud,
			base_tb, base_ud,
			"default"
		])

	if wanted != "" and sprite.animation != wanted:
		sprite.play(wanted)

	if moving:
		sprite.speed_scale = clampf(absf(speed_val) / max_speed, 0.6, 1.6)
	else:
		sprite.speed_scale = 1.0
		sprite.pause()

func _dir_to_tb(v: Vector2) -> String:
	if absf(v.x) > absf(v.y):
		return "right" if v.x > 0.0 else "left"
	else:
		return "bottom" if v.y > 0.0 else "top"

func _tb_to_ud(tb: String) -> String:
	if tb == "bottom":
		return "down"
	if tb == "top":
		return "up"
	return tb

func _first_existing_anim(names: Array[String]) -> String:
	for n in names:
		if sprite.sprite_frames.has_animation(n):
			return n
	return ""
