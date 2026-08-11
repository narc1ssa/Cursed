extends Control

@onready var title_label: Label = $Panel/VBoxContainer/Label
@onready var option1: Button = $Panel/VBoxContainer/Option1
@onready var option2: Button = $Panel/VBoxContainer/Option2
@onready var option3: Button = $Panel/VBoxContainer/Option3

var buttons: Array[Button] = []
var player: Node = null
var current_options: Array[Dictionary] = []


func _ready() -> void:
	# Экран и кнопки работают, даже когда игра на паузе
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	add_to_group("upgrade_screen")

	buttons = [option1, option2, option3]
	for i in range(buttons.size()):
		buttons[i].pressed.connect(_on_option_pressed.bind(i))

	visible = false


# --- Показать экран (вызывает WaveManager) ---
func show_screen() -> void:
	player = get_tree().get_first_node_in_group("player")
	if player == null:
		return

	get_tree().paused = true
	visible = true
	title_label.text = "Волна зачищена! Выбери улучшение:"
	_generate_options()


# --- Выбрать 3 случайных улучшения ---
func _generate_options() -> void:
	current_options = _get_all_upgrades()
	current_options.shuffle()

	for i in range(buttons.size()):
		if i < current_options.size():
			buttons[i].text = current_options[i]["name"]
			buttons[i].visible = true
		else:
			buttons[i].visible = false


# --- БАЗА УЛУЧШЕНИЙ: новые добавляй сюда ---
func _get_all_upgrades() -> Array[Dictionary]:
	return [
		{"name": "Урон +25%", "id": "damage"},
		{"name": "Скорость атаки +20%", "id": "attack_speed"},
		{"name": "Скорость бега +15%", "id": "speed"},
		{"name": "+25 к макс. HP и лечение", "id": "health"},
		{"name": "Снаряды летят быстрее", "id": "projectile_speed"},
	]


# --- Нажатие на кнопку ---
func _on_option_pressed(index: int) -> void:
	if index >= current_options.size():
		return

	_apply_upgrade(current_options[index]["id"])
	_hide_screen()


# --- Применение улучшения ---
func _apply_upgrade(id: String) -> void:
	if player == null:
		return

	match id:
		"damage":
			player.attack_damage = int(player.attack_damage * 1.25) + 1
		"attack_speed":
			player.attack_interval = maxf(0.15, player.attack_interval * 0.8)
			player.attack_timer.wait_time = player.attack_interval
		"speed":
			player.speed *= 1.15
		"health":
			player.max_health += 25
			player.current_health = player.max_health
			if player.health_bar:
				player.health_bar.max_value = player.max_health
				player.health_bar.value = player.current_health
		"projectile_speed":
			if player.projectile_scene:
				pass  # или меняй нужную переменную


# --- Скрыть экран и продолжить игру ---
func _hide_screen() -> void:
	visible = false
	get_tree().paused = false

	var wm = get_tree().get_first_node_in_group("wave_manager")
	if wm and wm.has_method("start_next_wave"):
		wm.start_next_wave()
