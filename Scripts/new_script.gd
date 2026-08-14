extends CharacterBody2D

# --- Характеристики ---
@export var speed: float = 200.0
@export var attack_damage: int = 25
@export var attack_interval: float = 0.8
@export var max_health: int = 100

# --- Путь к сцене главного меню ---
@export var main_menu_scene: String = "res://main_menu.tscn"
# --- Границы арены ---
@export var min_bound: Vector2 = Vector2(50, 50)
@export var max_bound: Vector2 = Vector2(1102, 598)

# --- Ссылки на ноды ---
@onready var attack_area: Area2D = $AttackArea
@onready var attack_timer: Timer = $AttackTimer
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var health_bar: ProgressBar = $HealthBar   # ← добавь эту строку

# --- Снаряд (если нужна стрельба) ---
@export var projectile_scene: PackedScene
@export var use_projectiles: bool = false

# --- Текущая цель ---
var current_target: Node2D = null
var facing: int = 1   # 1 — смотрит вправо, -1 — влево

# --- Здоровье ---
var current_health: int = 0
var _is_alive: bool = true

func _ready() -> void:
	add_to_group("player")
	sprite.play("default")
	
	current_health = max_health
	health_bar.max_value = max_health
	health_bar.value = current_health
	var ratio := float(current_health) / float(max_health)
	health_bar.modulate = Color.RED.lerp(Color.GREEN, ratio)
	# Настраиваем таймер атаки
	attack_timer.wait_time = attack_interval
	attack_timer.one_shot = false
	attack_timer.timeout.connect(_on_attack_timer_timeout)

	# Настраиваем зону атаки
	attack_area.monitoring = true
	attack_area.body_entered.connect(_on_attack_area_body_entered)
	attack_area.body_exited.connect(_on_attack_area_body_exited)

	attack_timer.start()


func _physics_process(delta: float) -> void:
	if not _is_alive:
		return

	# --- Движение ---
	var input_dir := Vector2(
		Input.get_axis("move_left", "move_right"),
		Input.get_axis("move_up", "move_down")
	)

	velocity = input_dir.normalized() * speed
	move_and_slide()

	# Границы арены
	global_position.x = clampf(global_position.x, min_bound.x, max_bound.x)
	global_position.y = clampf(global_position.y, min_bound.y, max_bound.y)

	# --- Определяем, куда смотрит игрок ---
	if input_dir.x != 0.0:
		facing = -1 if input_dir.x < 0.0 else 1
	elif current_target and is_instance_valid(current_target):
		# Стоит на месте — разворачиваемся к цели
		var to_target := current_target.global_position - global_position
		if absf(to_target.x) > 1.0:
			facing = -1 if to_target.x < 0.0 else 1

	# --- Выбираем анимацию ---
	var anim_name: String
	if input_dir != Vector2.ZERO:
		anim_name = "walk_left" if facing < 0 else "walk_right"
	else:
		anim_name = "idle_left" if facing < 0 else "idle_right"

	# Если анимации покоя нет — используем "default"
	if not sprite.sprite_frames.has_animation(anim_name):
		anim_name = "default"

	if sprite.animation != anim_name:
		sprite.play(anim_name)
# --- Получение урона ---
func take_damage(amount: int) -> void:
	if not _is_alive:
		return

	current_health -= amount
	current_health = max(current_health, 0)
	health_bar.value = current_health
	var ratio := float(current_health) / float(max_health)
	health_bar.modulate = Color.RED.lerp(Color.GREEN, ratio)

	print("Игрок получил урон: ", amount, " | HP: ", current_health, "/", max_health)

	if current_health <= 0:
		_die()


func is_alive() -> bool:
	return _is_alive


# --- Смерть игрока ---
func _die() -> void:
	_is_alive = false
	velocity = Vector2.ZERO
	current_target = null

	# Останавливаем атаки
	attack_timer.stop()

	# Звук смерти

	# Анимация смерти, если она есть в спрайте
	if sprite and sprite.sprite_frames and sprite.sprite_frames.has_animation("dead"):
		sprite.play("dead")

	# Показываем надпись "Вы погибли"
	_show_death_screen()

	# Переход в главное меню через 1.5 секунды
	get_tree().create_timer(1.5).timeout.connect(_go_to_main_menu)


# --- Экран смерти ---
func _show_death_screen() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)

	var overlay := ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.6)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(overlay)

	var label := Label.new()
	label.text = "ВЫ ПОГИБЛИ"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.add_theme_font_size_override("font_size", 48)
	label.add_theme_color_override("font_color", Color(1.0, 0.2, 0.2))
	canvas.add_child(label)


# --- Переход в главное меню ---
func _go_to_main_menu() -> void:
	get_tree().change_scene_to_file(main_menu_scene)


# --- Поиск ближайшего врага ---
func _find_closest_enemy() -> Node2D:
	var enemies := attack_area.get_overlapping_bodies()
	var closest: Node2D = null
	var min_dist := INF

	for enemy in enemies:
		if not is_instance_valid(enemy):
			continue

		if not enemy.is_in_group("enemies"):
			continue

		if not enemy.has_method("take_damage"):
			continue

		if enemy.has_method("is_alive") and not enemy.is_alive():
			continue

		var dist := global_position.distance_to(enemy.global_position)

		if dist < min_dist:
			min_dist = dist
			closest = enemy

	return closest


# --- Атака по таймеру ---
func _on_attack_timer_timeout() -> void:
	if not _is_alive:
		return

	current_target = _find_closest_enemy()

	if current_target and is_instance_valid(current_target):
		_perform_attack(current_target)


func _perform_attack(target: Node2D) -> void:
	if use_projectiles and projectile_scene:
		_shoot_projectile(target)
	else:
		_melee_attack(target)


func _melee_attack(target: Node2D) -> void:
	if not is_instance_valid(target):
		return

	if target.has_method("take_damage"):
		target.take_damage(attack_damage)
		print("Атака! Урон: ", attack_damage, " по ", target.name)


func _shoot_projectile(target: Node2D) -> void:
	if not projectile_scene:
		return

	var projectile = projectile_scene.instantiate()
	get_tree().current_scene.add_child(projectile)

	projectile.global_position = global_position

	var direction = (target.global_position - global_position).normalized()

	if projectile.has_method("setup"):
		projectile.setup(direction, attack_damage, "enemies")
	else:
		push_warning("Снаряд не имеет метода setup(direction, damage).")


# --- Сигналы зоны атаки ---
func _on_attack_area_body_entered(body: Node2D) -> void:
	if body.is_in_group("enemies"):
		if current_target == null or not is_instance_valid(current_target):
			current_target = body


func _on_attack_area_body_exited(body: Node2D) -> void:
	if body == current_target:
		current_target = _find_closest_enemy()
