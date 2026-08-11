extends Control

# Путь к сцене уровня (проверь имя своего файла уровня!)
@export var level_scene: String = "res://Mainlevel.tscn"

@onready var play_button: Button = $VBoxContainer/PlayButton
@onready var quit_button: Button = $VBoxContainer/QuitButton


func _ready() -> void:
	play_button.pressed.connect(_on_play_pressed)
	quit_button.pressed.connect(_on_quit_pressed)


# Начать / повторить уровень
func _on_play_pressed() -> void:
	get_tree().change_scene_to_file(level_scene)


# Выход из игры
func _on_quit_pressed() -> void:
	get_tree().quit()