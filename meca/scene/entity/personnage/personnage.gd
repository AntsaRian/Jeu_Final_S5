extends CharacterBody2D

@export var walk_speed: float = 170.0
@export var run_speed: float = 280.0
@export var accel: float = 1400.0
@export var friction: float = 1800.0

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var cam: Camera2D = $Camera2D
@onready var col: CollisionShape2D = $CollisionShape2D
@onready var sfx_enter: AudioStreamPlayer2D = $SfxEnter

var last_dir: String = "bottom" 


var in_vehicle: bool = false
var current_vehicle: Node2D = null

func _ready() -> void:
	add_to_group("player")

	cam.enabled = true
	cam.make_current()
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 8.0

	if sprite.sprite_frames and sprite.sprite_frames.has_animation("walk_bottom"):
		sprite.animation = "walk_bottom"
		sprite.frame = 0

func _physics_process(delta: float) -> void:
	
	if in_vehicle:
		velocity = Vector2.ZERO

		if current_vehicle != null:
			global_position = current_vehicle.global_position
		return

	var input_dir: Vector2 = _get_dir_from_actions()
	var sprinting: bool = Input.is_action_pressed("shift")

	var target_speed: float = run_speed if sprinting else walk_speed
	var target_vel: Vector2 = input_dir * target_speed

	if input_dir != Vector2.ZERO:
		velocity = velocity.move_toward(target_vel, accel * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)

	move_and_slide()
	_update_animation(input_dir, sprinting)

func _get_dir_from_actions() -> Vector2:
	var x: float = Input.get_axis("walk_left", "walk_right")
	var y: float = Input.get_axis("walk_top", "walk_bottom")

	var v: Vector2 = Vector2(x, y)
	return v.normalized() if v.length() > 0.0 else Vector2.ZERO

func _update_animation(input_dir: Vector2, sprinting: bool) -> void:
	if input_dir != Vector2.ZERO:
		last_dir = _dir_from_vector(input_dir)
		var prefix: String = "run_" if sprinting else "walk_"
		var anim: String = prefix + last_dir

		if sprite.animation != anim:
			sprite.animation = anim
		if not sprite.is_playing():
			sprite.play()
	else:
		var idle_anim: String = "walk_" + last_dir
		if sprite.animation != idle_anim:
			sprite.animation = idle_anim
		sprite.stop()
		sprite.frame = 0

func _dir_from_vector(v: Vector2) -> String:
	if absf(v.x) > absf(v.y):
		return "right" if v.x > 0.0 else "left"
	else:
		return "bottom" if v.y > 0.0 else "top"



# --- API appelée par la voiture ---
func enter_vehicle(vehicle: Node2D) -> void:
	sfx_enter.play()
	in_vehicle = true
	current_vehicle = vehicle
	

	sprite.visible = false
	col.disabled = true
	velocity = Vector2.ZERO

func exit_vehicle(spawn_pos: Vector2) -> void:
	in_vehicle = false
	current_vehicle = null

	global_position = spawn_pos
	sprite.visible = true
	col.disabled = false
