# altar_madona.gd — altar de preces da Madona = checkpoint (a "fogueira" do jogo).
# Começa com o braseiro apagado (export `aceso`). Com o Player perto (área `Alcance`), E (`interagir`) acende:
# o fogo sobe aos poucos (FogoVentre reaproveitado) e o altar emite `acendido`. Aceso, E emite `descanso_pedido`.
# Aceso, vira o ponto de respawn ao morrer; descansar enche vida, stamina e Fervor e renasce os inimigos
# (Cenarios/descanso.gd, criado pelo Player). Acender não descansa.
class_name AltarMadona
extends Node3D

signal acendido(altar: AltarMadona)
signal descanso_pedido(altar: AltarMadona)

@export var aceso: bool = false
## Intensidade do fogo aceso (FogoVentre.intensidade) e tempo para chegar nela.
@export var intensidade_acesa: float = 1.8
@export var tempo_acender: float = 0.8
@export var texto_acender: String = "E — acender o braseiro"
@export var texto_descansar: String = "E — descansar"

var _player_perto := false

@onready var fogo: FogoVentre = $Fogo
@onready var dica: Label3D = $Dica


func _ready() -> void:
	fogo.intensidade = intensidade_acesa if aceso else 0.0
	dica.hide()
	$Alcance.body_entered.connect(func(b: Node3D): if b.is_in_group(&"player"): _mudar_perto(true))
	$Alcance.body_exited.connect(func(b: Node3D): if b.is_in_group(&"player"): _mudar_perto(false))


func _mudar_perto(perto: bool) -> void:
	_player_perto = perto
	dica.text = texto_descansar if aceso else texto_acender
	dica.visible = perto


func _unhandled_input(event: InputEvent) -> void:
	if not _player_perto or not event.is_action_pressed(&"interagir"):
		return
	get_viewport().set_input_as_handled()
	if aceso:
		descansar()
	else:
		acender()


## Descanso: vida, stamina e Fervor cheios, inimigos renascem e este altar vira o ponto de respawn (Descanso).
func descansar() -> void:
	var d := Descanso.obter(self)
	if d:
		d.descansar(self)
	descanso_pedido.emit(self)   # #insira aqui o arquivo de áudio (descanso)


## Onde o Player renasce: 2,2 m à frente do braseiro (+Z local), um pouco acima do chão.
func ponto_respawn() -> Vector3:
	return global_transform * Vector3(0, 0.5, 2.2)


func acender() -> void:
	if aceso:
		return
	aceso = true
	# #insira aqui o arquivo de áudio (fogo acendendo / crepitar em loop)
	create_tween().tween_property(fogo, ^"intensidade", intensidade_acesa, tempo_acender) \
		.from(0.05).set_ease(Tween.EASE_OUT)
	dica.text = texto_descansar
	var d := Descanso.obter(self)
	if d:
		d.ativar_altar(self)   # aceso = ponto de respawn ao morrer
	acendido.emit(self)
