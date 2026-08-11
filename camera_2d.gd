extends Camera2D

@export var smooth_speed: float = 5.0

var target: Node2D = null


func _ready() -> void:
	# Эта камера — главная для экрана
	make_current()


func _physics_process(delta: float) -> void:
	# Ищем игрока, пока не нашли
	if target == null or not is_instance_valid(target):
		target = get_node_or_null("../player") as Node2D

		if target == null:
			target = get_tree().get_first_node_in_group("player") as Node2D

		if target == null:
			return

	# Плавно догоняем игрока
	var t := minf(smooth_speed * delta, 1.0)
	global_position = global_position.lerp(target.global_position, t)
