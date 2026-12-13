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


## Retorna true se o golpe foi aceito (false = invulnerável).
func receber_golpe(dano: int, hitbox: Hitbox) -> bool:
	if not ativa:
		return false
	golpe_recebido.emit(dano, hitbox)
	if dono == null:
		return true
	# receber_ataque informa quem bateu (o Player usa no deflect, para dar dano de postura no atacante).
	if dono.has_method(&"receber_ataque"):
		dono.receber_ataque(dano, hitbox.dono, hitbox.ardiloso)
	elif dono.has_method(&"take_damage"):
		dono.take_damage(dano)
	return true
