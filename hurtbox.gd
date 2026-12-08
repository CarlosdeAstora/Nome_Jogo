# hurtbox.gd
# Área que RECEBE dano. Repassa o golpe para o dono (um Personagem) via take_damage.
# Desligar "ativa" ignora golpes (base para i-frames).
class_name Hurtbox
extends Area3D

signal golpe_recebido(dano: int, hitbox: Hitbox)

## Quem leva o dano. Vazio = o pai.
@export var dono: Node
## Falso = invulnerável (golpes são ignorados).
@export var ativa: bool = true


func _ready() -> void:
	if dono == null:
		dono = get_parent()
	monitoring = false


func receber_golpe(dano: int, hitbox: Hitbox) -> void:
	if not ativa:
		return
	golpe_recebido.emit(dano, hitbox)
	if dono and dono.has_method(&"take_damage"):
		dono.take_damage(dano)
