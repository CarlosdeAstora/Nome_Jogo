# damage_cube.gd
extends Area3D

@export var damage_amount: int = 10
@export var damage_interval: float = 1.0   # segundos entre ticks de dano, se ficar parado dentro
@export var damage_once: bool = false       # true = dano só na entrada, false = dano contínuo por tempo

var _bodies_inside: Dictionary = {}  # body -> tempo desde o último dano

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _process(delta: float) -> void:
	if damage_once:
		return
	for body in _bodies_inside.keys():
		_bodies_inside[body] += delta
		if _bodies_inside[body] >= damage_interval:
			_bodies_inside[body] = 0.0
			_deal_damage(body)

func _on_body_entered(body: Node3D) -> void:
	if not body.has_method("take_damage"):
		return

	# dano imediato ao entrar (uma única vez)
	_deal_damage(body)

	# se não for "dano só na entrada", continua causando dano pelo _process
	if not damage_once:
		_bodies_inside[body] = 0.0

func _on_body_exited(body: Node3D) -> void:
	_bodies_inside.erase(body)

func _deal_damage(body: Node3D) -> void:
	body.take_damage(damage_amount)
