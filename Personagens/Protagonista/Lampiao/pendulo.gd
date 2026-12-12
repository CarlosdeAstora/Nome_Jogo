# pendulo.gd — faz um objeto pendurado (lampião no quadril) balançar com o movimento de quem o carrega.
# A origem do nó é o ponto de pendurar; o objeto fica abaixo dela (-Y local). Um "peso" a `comprimento` m do ponto cai
# com a gravidade, perde velocidade por `amortecimento` e fica preso à distância (corda rígida); o nó gira para
# apontar para ele, mantendo a frente do pai. Sem @tool: no editor fica na orientação do osso.
class_name Pendulo
extends Node3D

@export var comprimento: float = 0.25
@export var gravidade: float = 9.8
@export var amortecimento: float = 5.0
@export var angulo_max: float = 40.0    ## graus a partir da vertical

var _peso := Vector3.ZERO
var _anterior := Vector3.ZERO
var _pivo_anterior := Vector3.ZERO
var _iniciado := false


func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	var pivo := global_position
	if not _iniciado or _peso.distance_to(pivo) > comprimento * 4.0:   # começo ou teleporte (respawn)
		_peso = pivo + Vector3.DOWN * comprimento
		_anterior = _peso
		_pivo_anterior = pivo
		_iniciado = true
	var vel := (_peso - _anterior) / delta
	vel += Vector3.DOWN * gravidade * delta
	# amortece só o balanço (velocidade relativa ao ponto de pendurar): andando reto ele não fica inclinado
	var vel_pivo := (pivo - _pivo_anterior) / delta
	vel = vel_pivo + (vel - vel_pivo) * exp(-amortecimento * delta)
	_pivo_anterior = pivo
	_anterior = _peso
	_peso += vel * delta
	var d := (_peso - pivo).normalized()
	if d == Vector3.ZERO:
		d = Vector3.DOWN
	var ang := d.angle_to(Vector3.DOWN)
	var lim := deg_to_rad(angulo_max)
	if ang > lim:
		d = Vector3.DOWN.slerp(d, lim / ang).normalized()
	_peso = pivo + d * comprimento
	var cima := -d
	var frente := get_parent_node_3d().global_basis.z if get_parent_node_3d() else Vector3.BACK
	var x := cima.cross(frente)
	if x.length() < 1e-3:
		x = cima.cross(Vector3.RIGHT)
	x = x.normalized()
	var s := global_basis.get_scale()
	global_basis = Basis(x, cima, x.cross(cima)).scaled(s)
