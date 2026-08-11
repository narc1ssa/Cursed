extends CharacterBody2D

@export var max_health: int = 100
@export var move_speed: float = 80.0

# --- Урон при касании ---
@export var attack_damage: int = 10
@export var attack_interval: float = 1.0

# --- Стрельба ---
@export var use_projectiles: bool = false
@export var projectile_scene: PackedScene
@export var shoot_damage: int = 10
@export var shoot_interval: float = 1.5

var current_health: int = 0
var _is_alive: bool = true
var _attack_cooldown: float = 0.0
var _player_in_range: bool = false

@onready var shoot_timer: Timer = $Timer
@onready var detect_area: Area2D = $detectarea
@onready var health_bar = $HealthBar
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	add_to_group("enemies")
	current_health = max_health
	
	if sprite:
		sprite.play("default") 
	
	if health_bar:
		health_bar.max_value = max_health
		health_bar.value = current_health

	# Следим, вошёл ли игрок в зону обнаружения
	if detect_area:
		detect_area.body_entered.connect(_on_detect_area_body_entered)
		detect_area.body_exited.connect(_on_detect_area_body_exited)

	# Таймер выстрелов
	if shoot_timer:
		shoot_timer.wait_time = shoot_interval
		shoot_timer.one_shot = false
		shoot_timer.timeout.connect(_on_shoot_timer_timeout)
		shoot_timer.start()


func _physics_process(delta: float) -> void:
	if not _is_alive:
		return

	_attack_cooldown = max(_attack_cooldown - delta, 0.0)

	var player = get_tree().get_first_node_in_group("player")

	if player == null or not is_instance_valid(player):
		velocity = Vector2.ZERO
		move_and_slide()
		return

	if player.has_method("is_alive") and not player.is_alive():
		velocity = Vector2.ZERO
		move_and_slide()
		return

	var direction = (player.global_position - global_position).normalized()
	velocity = direction * move_speed

	move_and_slide()

	# --- Урон при касании ---
	if _attack_cooldown <= 0.0:
		for i in get_slide_collision_count():
			var collision := get_slide_collision(i)
			var body := collision.get_collider() as Node

			if body == null:
				continue

			if body.is_in_group("player") and body.has_method("take_damage"):
				body.take_damage(attack_damage)
				_attack_cooldown = attack_interval
				break


# --- Стрельба ---
func _on_shoot_timer_timeout() -> void:
	if not _is_alive or not use_projectiles or not projectile_scene:
		return

	# Стреляем, только если игрок в зоне обнаружения
	if not _player_in_range:
		return

	var player = get_tree().get_first_node_in_group("player")

	if player == null or not is_instance_valid(player):
		return

	if player.has_method("is_alive") and not player.is_alive():
		return

	_shoot_at(player)


func _shoot_at(target: Node2D) -> void:
	var projectile = projectile_scene.instantiate()
	get_tree().current_scene.add_child(projectile)

	projectile.global_position = global_position

	var direction = (target.global_position - global_position).normalized()

	if projectile.has_method("setup"):
		projectile.setup(direction, shoot_damage, "player")


func _on_detect_area_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_in_range = true


func _on_detect_area_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_in_range = false


func take_damage(amount: int) -> void:
	if not _is_alive:
		return
	if health_bar:
		health_bar.value = current_health

	current_health -= amount
	current_health = max(current_health, 0)

	print(name, " получил урон: ", amount, " | HP: ", current_health, "/", max_health)

	if current_health <= 0:
		_die()


func is_alive() -> bool:
	return _is_alive


func _die() -> void:
	_is_alive = false

	set_physics_process(false)
	collision_layer = 0
	collision_mask = 0

	if shoot_timer:
		shoot_timer.stop()

	print(name, " погиб!")

	queue_free()
