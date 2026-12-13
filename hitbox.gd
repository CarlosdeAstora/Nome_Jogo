# hitbox.gd
# Área que CAUSA dano (ex.: a lâmina da espada). Fica desligada e só é ligada nos quadros do golpe,
# por faixas de método nos clipes de ataque (ver CLAUDE.md, seção 5).
# Cada ativação acerta cada alvo no máximo uma vez.
class_name Hitbox
extends Area3D

## Golpe aceito por uma hurtbox (alvo = dono dela). O Player usa para ganhar Fervor.
signal acertou(alvo: Node)

## Quem está atacando: nunca acerta a própria hurtbox. Vazio = o pai.
@export var dono: Node

var dano: int = 0
## Golpe ardiloso: a hurtbox repassa ao dono, que não aceita deflect nem bloqueio (só esquiva).
var ardiloso := false
var _atingidos: Array[Hurtbox] = []


func _ready() -> void:
	if dono == null:
		dono = get_parent()
	monitorable = false
	monitoring = false
	area_entered.connect(_on_area_entered)


## Liga a área com o dano deste golpe e esquece os alvos do golpe anterior.
func ativar(valor: int) -> void:
	dano = valor
	_atingidos.clear()
	set_deferred(&"monitoring", true)


func desativar() -> void:
	set_deferred(&"monitoring", false)


func _on_area_entered(area: Area3D) -> void:
	var hurtbox := area as Hurtbox
	if hurtbox == null or hurtbox.dono == dono or hurtbox in _atingidos:
		return
	_atingidos.append(hurtbox)
	if hurtbox.receber_golpe(dano, self):
		acertou.emit(hurtbox.dono)
