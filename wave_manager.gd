extends Node

# --- Типы врагов ---
@export var enemy_scenes: Array[PackedScene] = []

# --- Босс ---
@export var boss_scene: PackedScene          # сцена босса
@export var boss_every_n_waves: int = 5      # босс каждую N-ную волну
@export var boss_health_increase: int = 100  # +HP боссу с каждой босс-волной
@export var boss_minions_count: int = 0      # сколько обычных врагов выходит вместе с боссом

# --- Настройки волн ---
@export var base_enemy_count: int = 3
@export var enemies_increase_per_wave: int = 2
@export var health_increase_per_wave: int = 0
@export var rest_time_between_waves: float = 5.0
@export var spawn_interval: float = 0.5

# --- Ноды ---
@onready var wave_timer: Timer = $WaveTimer
@onready var spawn_timer: Timer = $SpawnTimer
@onready var wave_label: Label = get_node_or_null("../UI/WaveLabel")

# --- Состояние ---
var current_wave: int = 0
var enemies_to_spawn: int = 0
var enemies_alive: int = 0

# --- Босс-UI ---
@export var boss_title: String = "БОСС"

var boss_node: Node = null
var boss_canvas: CanvasLayer = null
var boss_bar: ProgressBar = null
var boss_name_label: Label = null


func _ready() -> void:
	wave_timer.one_shot = true
	spawn_timer.one_shot = false
	add_to_group("wave_manager")

	wave_timer.timeout.connect(_on_wave_timer_timeout)
	spawn_timer.timeout.connect(_on_spawn_timer_timeout)

	_update_label("Приготовьтесь...")
	wave_timer.start(3.0)


# --- Босс-волна ли это? ---
func _is_boss_wave(wave: int) -> bool:
	return boss_every_n_waves > 0 and wave % boss_every_n_waves == 0


# --- Запуск следующей волны ---
func start_next_wave() -> void:
	current_wave += 1

	if _is_boss_wave(current_wave) and boss_scene:
		_start_boss_wave()
	else:
		_start_regular_wave()


func _start_regular_wave() -> void:
	enemies_to_spawn = base_enemy_count + (current_wave - 1) * enemies_increase_per_wave

	_update_label("Волна: %d" % current_wave)
	print("=== Волна %d | врагов: %d ===" % [current_wave, enemies_to_spawn])

	spawn_timer.start(spawn_interval)
	_spawn_one()


func _start_boss_wave() -> void:
	enemies_to_spawn = boss_minions_count

	_update_label("!!! БОСС — волна %d !!!" % current_wave)
	print("=== БОСС-ВОЛНА %d ===" % current_wave)

	_spawn_boss()

	# Миньоны для босса, если заданы
	if enemies_to_spawn > 0:
		spawn_timer.start(spawn_interval)
		_spawn_one()


func _spawn_boss() -> void:
	var boss = boss_scene.instantiate()

	# Босс становится сильнее с каждой босс-волной
	if boss_health_increase > 0 and "max_health" in boss:
		boss.max_health += boss_health_increase * (current_wave / boss_every_n_waves - 1)

	get_tree().current_scene.add_child(boss)
	boss.global_position = _get_spawn_position()

	boss.tree_exited.connect(_on_enemy_removed)
	enemies_alive += 1

	# --- Новое: запоминаем босса и показываем полоску ---
	boss_node = boss

	# Скрываем маленькую полоску над боссом — теперь будет большая сверху
	var small_bar = boss.get_node_or_null("HealthBar")
	if small_bar:
		small_bar.visible = false

	_create_boss_ui()


func _spawn_one() -> void:
	if enemies_to_spawn <= 0:
		return
	enemies_to_spawn -= 1
	_spawn_enemy()


func _spawn_enemy() -> void:
	if enemy_scenes.is_empty():
		push_warning("WaveManager: массив enemy_scenes пустой! Перетащи сцены врагов в Inspector.")
		return

	var scene: PackedScene = enemy_scenes[randi() % enemy_scenes.size()]
	var enemy = scene.instantiate()

	if health_increase_per_wave > 0 and "max_health" in enemy:
		enemy.max_health += health_increase_per_wave * (current_wave - 1)

	get_tree().current_scene.add_child(enemy)
	enemy.global_position = _get_spawn_position()

	enemy.tree_exited.connect(_on_enemy_removed)
	enemies_alive += 1


func _get_spawn_position() -> Vector2:
	var points := get_tree().get_nodes_in_group("spawn_points")
	if not points.is_empty():
		var point = points[randi() % points.size()]
		return point.global_position

	var vp := get_viewport().get_visible_rect().size
	return Vector2(randf_range(50, vp.x - 50), randf_range(50, vp.y - 50))


func _on_spawn_timer_timeout() -> void:
	if enemies_to_spawn > 0:
		_spawn_one()
	else:
		spawn_timer.stop()
		_check_wave_complete()


func _on_enemy_removed() -> void:
	enemies_alive -= 1
	_check_wave_complete()


func _check_wave_complete() -> void:
	if enemies_to_spawn <= 0 and enemies_alive <= 0:
		print("Волна %d зачищена!" % current_wave)
		_update_label("Волна %d зачищена!" % current_wave)

		# Показываем экран апгрейда вместо паузы между волнами
		var screen = get_tree().get_first_node_in_group("upgrade_screen")
		if screen and screen.has_method("show_screen"):
			screen.show_screen()
		else:
			wave_timer.start(rest_time_between_waves)


func _on_wave_timer_timeout() -> void:
	start_next_wave()


func _update_label(text: String) -> void:
	if wave_label:
		wave_label.text = text

# --- Создание большой полоски здоровья босса ---
func _create_boss_ui() -> void:
	_remove_boss_ui()  # на всякий случай, если осталась старая

	boss_canvas = CanvasLayer.new()
	add_child(boss_canvas)

	# Имя босса
	boss_name_label = Label.new()
	boss_name_label.text = boss_title
	boss_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_name_label.add_theme_font_size_override("font_size", 22)
	boss_name_label.add_theme_color_override("font_color", Color(1.0, 0.3, 0.3))
	boss_name_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	boss_name_label.offset_top = 8
	boss_name_label.offset_bottom = 36
	boss_canvas.add_child(boss_name_label)

	# Полоска здоровья
	boss_bar = ProgressBar.new()
	boss_bar.show_percentage = false
	boss_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	boss_bar.offset_left = 200
	boss_bar.offset_right = -200
	boss_bar.offset_top = 40
	boss_bar.offset_bottom = 64

	if "max_health" in boss_node:
		boss_bar.max_value = boss_node.max_health
	if "current_health" in boss_node:
		boss_bar.value = boss_node.current_health

	# Красная полоска на тёмной подложке
	var fill_style := StyleBoxFlat.new()
	fill_style.bg_color = Color(0.75, 0.1, 0.1)
	fill_style.set_corner_radius_all(4)
	boss_bar.add_theme_stylebox_override("fill", fill_style)

	var track_style := StyleBoxFlat.new()
	track_style.bg_color = Color(0.15, 0.05, 0.05)
	track_style.set_corner_radius_all(4)
	boss_bar.add_theme_stylebox_override("background", track_style)

	boss_canvas.add_child(boss_bar)


# --- Удаление полоски ---
func _remove_boss_ui() -> void:
	if boss_canvas and is_instance_valid(boss_canvas):
		boss_canvas.queue_free()

	boss_canvas = null
	boss_bar = null
	boss_name_label = null


# --- Обновление полоски каждый кадр ---
func _process(_delta: float) -> void:
	if boss_node and is_instance_valid(boss_node):
		if boss_bar and "current_health" in boss_node:
			boss_bar.value = boss_node.current_health
	elif boss_canvas != null:
		# Босс умер — убираем полоску
		boss_node = null
		_remove_boss_ui()
