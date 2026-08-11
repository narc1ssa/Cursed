extends Area2D

@export var speed: float = 400.0
@export var lifetime: float = 3.0

var direction: Vector2 = Vector2.ZERO
var damage: int = 10
var hit_group: String = "player"


# Вызывается тем, кто выстрелил
func setup(dir: Vector2, dmg: int, group: String = "player") -> void:
	direction = dir
	damage = dmg
	hit_group = group
	rotation = dir.angle()


func _ready() -> void:
	body_entered.connect(_on_body_entered)

	# Уничтожаем снаряд через lifetime секунд, чтобы не летел вечно
	get_tree().create_timer(lifetime).timeout.connect(queue_free)


func _physics_process(delta: float) -> void:
	position += direction * speed * delta


func _on_body_entered(body: Node2D) -> void:
	# Урон получает только тот, кто состоит в нужной группе
	if body.is_in_group(hit_group) and body.has_method("take_damage"):
		body.take_damage(damage)
		queue_free()
