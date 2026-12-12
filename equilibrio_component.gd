# equilibrio_component.gd
# Equilíbrio (poise): cada golpe que passa dano tira `dano_equilibrio` (1 por padrão). Ao chegar a 0 a entidade
# perde o equilíbrio e o dono entra no flinch (animação que interrompe tudo e não pode ser cancelada).
# Volta ao máximo depois de `tempo_recuperacao` s sem levar golpe, ou quando o dono termina o flinch (restaurar).
# Só sofre flinch quem tem este nó (nome "equilibrio_component").
class_name EquilibrioComponent
extends Node

signal desequilibrado

## Golpes que aguenta: com 2, o primeiro golpe não faz nada e o segundo causa o flinch.
@export var maximo: int = 2
## Segundos sem levar golpe para o equilíbrio voltar ao máximo.
@export var tempo_recuperacao: float = 4.0

var atual: int
var _sem_golpe: float = 0.0


func _ready() -> void:
	atual = maximo


func _process(delta: float) -> void:
	if atual >= maximo:
		return
	_sem_golpe += delta
	if _sem_golpe >= tempo_recuperacao:
		restaurar()


## Tira equilíbrio. Retorna true se este golpe zerou o equilíbrio (o dono deve entrar no flinch).
func levar_golpe(quantidade: int = 1) -> bool:
	_sem_golpe = 0.0
	if atual <= 0:
		return false   # já desequilibrado (no flinch): não recomeça
	atual = maxi(atual - quantidade, 0)
	if atual == 0:
		desequilibrado.emit()
		return true
	return false


func restaurar() -> void:
	atual = maximo
	_sem_golpe = 0.0
