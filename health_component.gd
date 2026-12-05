class_name HealthComponent
extends Node

signal health_changed(current: int, max: int)
signal died

## Vida máxima desta entidade. Configure no Inspector (Player, inimigos, bosses).
@export var max_health: int = 100

var health: int = 0:
	set(value):
		var old_health := health
		health = clampi(value, 0, max_health)
		health_changed.emit(health, max_health)
		if health <= 0 and old_health > 0:   # só avisa a morte uma vez
			died.emit()

func _ready() -> void:
	# O valor de max_health do Inspector só existe a partir daqui,
	# por isso a vida inicial é definida no _ready e não na declaração da variável.
	health = max_health

func get_Health() -> int:
	return health
func set_Health(value: int) -> void:
	health = value
