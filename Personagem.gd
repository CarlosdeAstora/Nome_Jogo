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

@export_group("Sons")
## Volume (dB) do som de lâmina cortando carne quando este personagem leva um golpe físico.
@export var volume_corte_db: float = 0.0
## Altura (m) acima da origem onde o som do corte toca.
@export var altura_som_corte: float = 1.2
## Volume (dB) do "swoosh" (arma cortando o ar) quando este personagem desfere um golpe físico.
@export var volume_swoosh_db: float = -4.0

## Lâmina na carne (gravação do Carlos, recortada por E:\Godot\scripts_audio\recortar_gravacoes.py).
const SONS_CORTE: Array[AudioStream] = [preload("res://Audio/SFX/corte/corte_1.wav"),
	preload("res://Audio/SFX/corte/corte_2.wav"), preload("res://Audio/SFX/corte/corte_3.wav"),
	preload("res://Audio/SFX/corte/corte_4.wav")]
## Arma cortando o ar (gravação do Carlos), tocada quando a janela de dano do golpe abre.
const SONS_SWOOSH: Array[AudioStream] = [preload("res://Audio/SFX/swoosh/swoosh_1.wav"),
	preload("res://Audio/SFX/swoosh/swoosh_2.wav"), preload("res://Audio/SFX/swoosh/swoosh_3.wav")]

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
## devolver o deflect; o padrão é só levar o dano. `ardiloso` = golpe que não aceita deflect nem bloqueio.
func receber_ataque(amount: int, atacante: Node, _ardiloso: bool = false) -> void:
	take_damage(amount)
	tocar_corte(atacante)


## Lâmina na carne: um golpe físico passou dano a este personagem. Toca o som e solta um jato de sangue
## (Faiscas.SANGUE) para longe de quem bateu (sem atacante, para a frente do personagem).
func tocar_corte(atacante: Node = null) -> void:
	var ponto := global_position + Vector3.UP * altura_som_corte
	SomEfeito.tocar(self, ponto, SomEfeito.sorteio(SONS_CORTE), volume_corte_db)
	var direcao := -global_basis.z
	if atacante is Node3D and is_instance_valid(atacante):
		direcao = global_position - (atacante as Node3D).global_position
	direcao.y = 0.0
	direcao = direcao.normalized() if direcao.length() > 0.01 else Vector3.FORWARD
	Faiscas.emitir(self, ponto, direcao + Vector3.UP * 0.6, Faiscas.SANGUE)


## Som da arma cortando o ar: este personagem desferiu um golpe físico (a janela de dano abriu).
func tocar_swoosh(posicao: Vector3) -> void:
	SomEfeito.tocar(self, posicao, SomEfeito.sorteio(SONS_SWOOSH), volume_swoosh_db)


func die() -> void:
	queue_free()  # comportamento padrão; o Player sobrescreve (respawn, game over, etc.)
