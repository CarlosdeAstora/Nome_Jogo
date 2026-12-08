# barra_vida_alvo.gd
# HUD do lock-on: barra de vida flutuando sobre a cabeça do inimigo travado e um marcador no
# peito dele. Fica na tela (CanvasLayer), projetada da posição 3D a cada quadro, então tem
# sempre o mesmo tamanho em pixels, como nos soulslike.
class_name BarraVidaAlvo
extends Control

## Altura (m, acima da origem do alvo) da barra, se o alvo não tiver "altura_barra_vida".
@export var altura_barra_padrao: float = 2.3
## Fração da altura da barra onde fica o marcador (≈ peito).
@export_range(0.0, 1.0) var fracao_marcador: float = 0.55

@onready var barra: Control = $Barra
@onready var vida: HealthBar = $Barra/HealthBar
@onready var marcador: Control = $Marcador
@onready var barra_postura: Control = $Postura
@onready var preenchimento_postura: ColorRect = $Postura/Preenchimento

## Espaço (px) entre a barra de vida e a de postura, logo abaixo dela.
@export var espaco_postura: float = 2.0
## Cor da postura: amarela quando baixa, vermelha perto de quebrar.
@export var cor_postura_baixa: Color = Color(0.95, 0.75, 0.2, 1)
@export var cor_postura_alta: Color = Color(1.0, 0.25, 0.1, 1)

var _alvo: Node3D = null
var _tem_vida: bool = false
var _postura: PosturaComponent = null


func _ready() -> void:
	visible = false


## Passa a seguir o alvo (null = esconde).
func seguir(alvo: Node3D) -> void:
	_alvo = alvo
	visible = alvo != null
	if alvo:
		var componente := alvo.get_node_or_null(^"health_component") as HealthComponent
		_tem_vida = componente != null
		if componente:
			vida.bind_to(componente)
		_postura = alvo.get_node_or_null(^"postura_component") as PosturaComponent
		_atualizar()
	else:
		_postura = null


func _process(_delta: float) -> void:
	# Não usar "if _alvo": um alvo liberado (queue_free) conta como falso e a barra ficaria parada na tela.
	if visible:
		_atualizar()


func _atualizar() -> void:
	if not is_instance_valid(_alvo):
		seguir(null)
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var altura: float = _alvo.get(&"altura_barra_vida") if _alvo.get(&"altura_barra_vida") != null \
		else altura_barra_padrao
	var topo := _alvo.global_position + Vector3.UP * altura
	var peito := _alvo.global_position + Vector3.UP * altura * fracao_marcador
	var atras := camera.is_position_behind(topo)
	barra.visible = _tem_vida and not atras
	marcador.visible = not camera.is_position_behind(peito)
	if not atras:
		var p := camera.unproject_position(topo)
		barra.position = (p - Vector2(barra.size.x * 0.5, barra.size.y)).round()
	_atualizar_postura(not atras)
	if marcador.visible:
		marcador.position = (camera.unproject_position(peito) - marcador.size * 0.5).round()


## Barra de postura sob a de vida: cresce do centro para as pontas (some quando vazia).
func _atualizar_postura(na_tela: bool) -> void:
	var fracao := 0.0
	if is_instance_valid(_postura) and _postura.max_postura > 0.0:
		fracao = 1.0 if _postura.quebrada else _postura.postura / _postura.max_postura
	barra_postura.visible = na_tela and fracao > 0.0
	if not barra_postura.visible:
		return
	barra_postura.position = barra.position + Vector2(0.0, barra.size.y + espaco_postura)
	var largura := roundf(barra_postura.size.x * fracao)
	preenchimento_postura.size = Vector2(largura, barra_postura.size.y)
	preenchimento_postura.position = Vector2(roundf((barra_postura.size.x - largura) * 0.5), 0.0)
	preenchimento_postura.color = cor_postura_baixa.lerp(cor_postura_alta, fracao * fracao)
