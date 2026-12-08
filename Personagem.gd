# Personagem.gd
# Base comum do Player e dos inimigos: gravidade, vida e morte.
class_name Personagem
extends CharacterBody3D

## É afetado pela gravidade?
@export var has_gravity: bool = true
## Pode se mover?
@export var can_move: bool = true
## Pode pular?
@export var can_jump: bool = true

@export_group("Gravidade")
## Aceleração da gravidade em m/s². 9.8 é a real; um pouco mais deixa o pulo menos "flutuante".
@export var gravity: float = 20.0
## Multiplicador da gravidade na descida (queda mais rápida que a subida).
@export var fall_gravity_multiplier: float = 1.6
## Multiplicador quando o botão de pulo é solto ainda subindo (pulo curto).
@export var low_jump_multiplier: float = 2.0

@onready var health_component: HealthComponent = $health_component


func apply_gravity(delta: float, is_holding_jump: bool = false) -> void:
	if not has_gravity or is_on_floor():
		return
	var gravity_multiplier := 1.0
	if velocity.y < 0.0:
		gravity_multiplier = fall_gravity_multiplier
	elif velocity.y > 0.0 and not is_holding_jump:
		gravity_multiplier = low_jump_multiplier
	velocity += Vector3.DOWN * gravity * gravity_multiplier * delta


func take_damage(amount: int) -> void:
	health_component.health -= amount


## Golpe com autor conhecido (o inimigo usa este). O Player sobrescreve para saber em quem
## devolver o deflect; o padrão é só levar o dano.
func receber_ataque(amount: int, _atacante: Node) -> void:
	take_damage(amount)


func die() -> void:
	queue_free()  # comportamento padrão; o Player sobrescreve (respawn, game over, etc.)
